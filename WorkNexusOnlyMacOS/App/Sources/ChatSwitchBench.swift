import AppKit
import Foundation
import QuartzCore

/// DEBUG builds only: `WN_DEMO_CHAT_CYCLE=<accountId>:<gid>,<gid>,…` opens those chats in turn, one every
/// `WN_DEMO_CHAT_CYCLE_SECONDS` (default 3), so the cost of switching conversations can be measured on a copied database
/// without anyone clicking. After each switch it prints the longest gap between screen frames in the next second (what
/// the performance log calls a late frame), whether or not the app is in front.
enum ChatSwitchBench {
    @MainActor
    static func start(chat: ChatWiring) {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        guard let spec = env["WN_DEMO_CHAT_CYCLE"], let colon = spec.firstIndex(of: ":") else { return }
        let accountId = String(spec[..<colon])
        let gids = spec[spec.index(after: colon)...].split(separator: ",").map(String.init)
        let pause = env["WN_DEMO_CHAT_CYCLE_SECONDS"].flatMap(Double.init) ?? 3
        guard !gids.isEmpty else { return }
        // `WN_DEMO_CHAT_CYCLE_COUNT=<n>`: stops after n switches, leaving those chats kept and the last one open.
        let count = env["WN_DEMO_CHAT_CYCLE_COUNT"].flatMap(Int.init) ?? Int.max
        let frames = FrameGaps()
        // `WN_DEMO_CHAT_ARRIVALS=<per second>[:shown|:hidden|:closed]`: from second 12 on, messages are written into the cycle's
        // chats in turn (all of them, only the one left on screen, or only the ones kept behind it) - a demo is offline,
        // so they stay local and are never sent. What a busy day of messages coming in costs, with nobody clicking.
        if let spec = env["WN_DEMO_CHAT_ARRIVALS"], let rate = Double(spec.split(separator: ":")[0]), rate > 0 {
            let which = spec.split(separator: ":").dropFirst().first.map(String.init)
            // With a cycle that never stops every chat is a target, shown and hidden in turn.
            let opened = Array(gids.prefix(min(count, gids.count)))
            let shown = count == Int.max ? "" : gids[(count - 1) % gids.count]
            // `:closed`: the chats of the list that were not opened (the list's own cost, no chat built for them).
            let targets = which == "shown" ? [shown] : which == "hidden" ? opened.filter { $0 != shown }
                : which == "closed" ? gids.filter { !opened.contains($0) } : opened
            let repository = chat.repository
            Task.detached {
                try? await Task.sleep(for: .seconds(12))
                var n = 0
                while !Task.isCancelled, !targets.isEmpty {
                    n += 1
                    let text = "Bench message \(n) " + String(repeating: "lorem ipsum dolor sit amet ", count: n % 4)
                    _ = await repository.sendText(accountId: accountId, chatGid: targets[n % targets.count], text: text, replyToId: nil, markdown: false)
                    try? await Task.sleep(for: .milliseconds(Int(1000 / rate)))
                }
            }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            var i = 0
            while !Task.isCancelled, i < count {
                // The first opens the Chat place on the account; then only the chat changes, as a click in the list does.
                if i == 0 { chat.show(accountId: accountId, chatGid: gids[0]) } else { chat.events.open(chatGid: gids[i % gids.count]) }
                frames.reset()
                _ = MainCPU.take()
                try? await Task.sleep(for: .seconds(1))
                // The main thread's CPU time is steadier than frame gaps on a loaded machine: it is the work the switch cost.
                print("BENCH switch \(i) to \(gids[i % gids.count].prefix(8)): main \(MainCPU.take()) ms, \(frames.summary)")
                fflush(stdout)
                i += 1
                try? await Task.sleep(for: .seconds(max(0, pause - 1)))
            }
        }
        #endif
    }
}

#if DEBUG
/// Gaps between display frames since the last `reset`.
@MainActor
final class FrameGaps: NSObject {
    private var link: CADisplayLink?
    private var last: CFTimeInterval?
    private var gaps: [CFTimeInterval] = []
    private var frame: CFTimeInterval = 1.0 / 60

    override init() {
        super.init()
        guard let screen = NSScreen.main else { return }
        let l = screen.displayLink(target: self, selector: #selector(tick(_:)))
        l.add(to: .main, forMode: .common)
        link = l
    }

    /// Keeps the time of the last frame: the gap that spans what the caller is about to do (or just did) is the one
    /// that matters most, and starting over from nothing left it out of every count.
    func reset() { gaps = [] }

    @objc private func tick(_ l: CADisplayLink) {
        if let last { gaps.append(l.timestamp - last) }
        last = l.timestamp
        if l.duration > 0 { frame = l.duration }
    }

    var summary: String {
        let late = gaps.map { $0 - frame }
        let worst = Int(((late.max() ?? 0) * 1000).rounded())
        let over = late.filter { $0 >= 0.05 }.count, over16 = late.filter { $0 >= 0.016 }.count
        let order = late.filter { $0 >= 0.008 }.map { String(Int(($0 * 1000).rounded())) }.joined(separator: ",")
        return "worst late \(worst) ms, \(over) late ≥50 ms, \(over16) late ≥16 ms, \(gaps.count) frames [\(order)]"
    }
}
#endif

#if DEBUG
import FeatureChat

/// `WN_DEMO_STICKERS=<set>,<set>,…` (with `WN_DEMO_CHAT_CYCLE` and `WN_DEMO_CHAT_CYCLE_COUNT=1` leaving a chat open): the
/// sticker panel beside the chat is opened on each of those sets in turn, left open three seconds and closed. For each it
/// prints what opening cost (the main thread's CPU and the frames of the first second), what it goes on costing while it
/// is open (animated stickers play) and the app's memory before and after.
@MainActor
enum StickerPanelBench {
    static func start(chat: ChatWiring) {
        guard let spec = ProcessInfo.processInfo.environment["WN_DEMO_STICKERS"] else { return }
        let packs = spec.split(separator: ",").map(String.init)
        guard !packs.isEmpty else { return }
        let frames = FrameGaps()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(8))
            var round = 0
            // `WN_DEMO_STICKERS_FLIP=<ms>`: the panel is only opened and closed, that far apart, with nothing printed -
            // for a `sample` of what opening costs, without the seconds it stays open.
            if let flip = ProcessInfo.processInfo.environment["WN_DEMO_STICKERS_FLIP"].flatMap(Int.init) {
                while !Task.isCancelled {
                    _ = await chat.services.stickers?.rememberPack(packs[round % packs.count])
                    NotificationCenter.default.post(name: ChatPanelProbe.emojiPanel, object: true)
                    try? await Task.sleep(for: .milliseconds(flip))
                    NotificationCenter.default.post(name: ChatPanelProbe.emojiPanel, object: false)
                    try? await Task.sleep(for: .milliseconds(flip))
                    round += 1
                }
            }
            // `WN_DEMO_STICKERS_HOLD=1`: the panel is opened once and left open, printing each second what it costs.
            if ProcessInfo.processInfo.environment["WN_DEMO_STICKERS_HOLD"] == "1" {
                _ = await chat.services.stickers?.rememberPack(packs[0])
                NotificationCenter.default.post(name: ChatPanelProbe.emojiPanel, object: true)
                while !Task.isCancelled {
                    frames.reset()
                    _ = MainCPU.take()
                    try? await Task.sleep(for: .seconds(1))
                    print("BENCH stickers held \(packs[0]): main \(MainCPU.take()) ms/s, \(frames.summary); memory \(footprint()) MB")
                    fflush(stdout)
                }
            }
            while !Task.isCancelled {
                let pack = packs[round % packs.count]
                _ = await chat.services.stickers?.rememberPack(pack)
                let before = footprint()
                frames.reset()
                _ = MainCPU.take()
                NotificationCenter.default.post(name: ChatPanelProbe.emojiPanel, object: true)
                try? await Task.sleep(for: .seconds(1))
                let opening = MainCPU.take(), first = frames.summary
                frames.reset()
                try? await Task.sleep(for: .seconds(2))
                let open = MainCPU.take() / 2, steady = frames.summary
                let memory = footprint()
                frames.reset()
                _ = MainCPU.take()
                NotificationCenter.default.post(name: ChatPanelProbe.emojiPanel, object: false)
                try? await Task.sleep(for: .seconds(1))
                print("BENCH stickers \(round) \(pack): opening main \(opening) ms, \(first); open main \(open) ms/s, \(steady); "
                      + "memory \(before) -> \(memory) MB; closing main \(MainCPU.take()) ms, \(frames.summary)")
                fflush(stdout)
                round += 1
            }
        }
    }

    /// The app's memory as Activity Monitor shows it, in MB.
    private static func footprint() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint >> 20) : 0
    }
}
#endif

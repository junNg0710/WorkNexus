#if DEBUG
import AppKit
import CoreUI

/// `WN_DEMO_PET_WALK=1`: prints each second what the pet's walk made the main thread do in it (`PetWalkProbe`), with the
/// main thread's CPU time and the display's frames - what a walk costs, against a second in which it stands.
@MainActor
enum PetWalkBench {
    private static var timer: Timer?
    private static var frames: FrameGaps?
    private static var last = (steps: 0, moves: 0, stepCPU: 0.0, timeline: 0, bodies: 0, cpu: 0.0)
    private static var second = 0

    static func start() {
        guard ProcessInfo.processInfo.environment["WN_DEMO_PET_WALK"] == "1" else { return }
        frames = FrameGaps()
        // `WN_DEMO_PET=window`: the pet in the window only moves while that can be seen, so the window is kept above the
        // others (without taking the keyboard) for as long as the measuring runs.
        if ProcessInfo.processInfo.environment["WN_DEMO_PET"] == "window" {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(2))
                guard let window = NSApp.windows.first(where: { $0.canBecomeMain }) else { return }
                window.level = .floating
                window.orderFrontRegardless()
            }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated {
                let now = (steps: PetWalkProbe.steps, moves: PetWalkProbe.moves, stepCPU: PetWalkProbe.stepCPU,
                           timeline: PetWalkProbe.timelineFrames, bodies: PetWalkProbe.spriteBodies, cpu: PetWalkProbe.threadCPU())
                second += 1
                print("BENCH pet \(second): \(now.steps - last.steps) steps, \(now.moves - last.moves) moves, step cpu "
                      + String(format: "%.2f", now.stepCPU - last.stepCPU) + " ms, \(now.timeline - last.timeline) timeline frames, "
                      + "\(now.bodies - last.bodies) sprite bodies, main cpu \(Int(now.cpu - last.cpu)) ms, \(frames?.summary ?? "")")
                fflush(stdout)
                frames?.reset()
                last = now
            }
        }
        if let timer { RunLoop.main.add(timer, forMode: .common) }
    }
}
#endif

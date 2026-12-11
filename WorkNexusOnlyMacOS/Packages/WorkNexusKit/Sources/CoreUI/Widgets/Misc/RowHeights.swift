/// Not in the Flutter app.
import CoreGraphics

/// How tall each row of a list scrolled by AppKit is, and so where each lies - measured from the end of the list, which
/// is what a `BottomRowList` holds on to (a chat's newest message): rows added or measured anew above a row never move
/// it. A `NativeScroll` reads the same from the start of the list (`above`).
///
/// A row not drawn yet counts for a guess, the average of the rows measured when it joined; the guess stays until the
/// row is drawn, so the rows under it do not shift each time the average does. With `guessFollows` it is the average
/// of the rows measured so far instead: the content is then about as tall as it will turn out, which is what a list
/// read from its start wants of the rows not reached yet.
public final class RowHeights {
    public var guessFollows = false
    /// Which rows have been measured, by index (only kept up for `guessFollows`).
    private var known: [Bool] = []
    public private(set) var ids: [AnyHashable] = []
    private var places: [AnyHashable: Int] = [:]
    private var heights: [CGFloat] = []
    private var measured: [AnyHashable: CGFloat] = [:]
    private var measuredSum: CGFloat = 0
    private var guessed: [AnyHashable: CGFloat] = [:]
    /// From the end of the content to the lower edge of each row, and the height of it all; rebuilt when `stale`.
    private var belows: [CGFloat] = []
    private var all: CGFloat = 0
    private var stale = false
    /// The room above the first row and under the last.
    public private(set) var topInset: CGFloat = 0
    public private(set) var bottomInset: CGFloat = 0

    /// What a row counts for before any row has been measured.
    public static let firstGuess: CGFloat = 64

    public init() {}

    public var count: Int { ids.count }
    public func index(of id: AnyHashable) -> Int? { places[id] }
    public func height(_ index: Int) -> CGFloat { rebuild(); return heights[index] }

    /// What a row never measured counts for.
    public var guess: CGFloat { measured.isEmpty ? Self.firstGuess : measuredSum / CGFloat(measured.count) }

    public func setInsets(top: CGFloat, bottom: CGFloat) {
        guard top != topInset || bottom != bottomInset else { return }
        topInset = top; bottomInset = bottom
        stale = true
    }

    /// The rows of the list, first to last. Those known keep their height.
    public func setRows(_ rows: [AnyHashable]) {
        guard rows != ids else { return }
        let guess = guess
        ids = rows
        places.removeAll(keepingCapacity: true)
        heights.removeAll(keepingCapacity: true)
        known.removeAll(keepingCapacity: true)
        for (index, id) in rows.enumerated() {
            places[id] = index
            known.append(measured[id] != nil)
            if let height = measured[id] ?? guessed[id] { heights.append(height) } else { guessed[id] = guess; heights.append(guess) }
        }
        forgetRowsGone()
        stale = true
    }

    /// The row `id` was laid out and is `height` tall.
    public func measure(_ id: AnyHashable, height: CGFloat) {
        guard let index = places[id], height.isFinite, height >= 0 else { return }
        measuredSum += height - (measured[id] ?? 0)
        if guessFollows, measured[id] != height { stale = true }
        measured[id] = height
        known[index] = true
        guard abs(heights[index] - height) > 0.01 else { return }
        heights[index] = height
        stale = true
    }

    /// The height of the content: the rows and the room around them.
    public var total: CGFloat { rebuild(); return all }

    /// From the end of the content to the lower edge of the row at `index`.
    public func below(_ index: Int) -> CGFloat { rebuild(); return belows[index] }

    /// From the start of the content to the upper edge of the row at `index`: what a list that holds on to its start
    /// (`NativeScroll`) places a row by. Rows added or measured anew under a row never move it.
    public func above(_ index: Int) -> CGFloat { rebuild(); return all - belows[index] - heights[index] }

    /// The rows that lie, at least in part, between `low` and `high` under the start of the content.
    public func rows(fromStart low: CGFloat, to high: CGFloat) -> Range<Int> { rebuild(); return rows(from: all - high, to: all - low) }

    /// The rows that lie, at least in part, between `low` and `high` above the end of the content.
    public func rows(from low: CGFloat, to high: CGFloat) -> Range<Int> {
        rebuild()
        guard !heights.isEmpty, high > low else { return 0..<0 }
        // Lower edges fall as the index rises, and so do upper edges: the rows wanted are one stretch.
        let first = firstIndex { belows[$0] < high }
        let end = firstIndex { belows[$0] + heights[$0] <= low }
        return first < end ? first..<end : first..<first
    }

    /// The first index for which `holds` is true, given it is false up to some row and true from there on.
    private func firstIndex(where holds: (Int) -> Bool) -> Int {
        var low = 0, high = heights.count
        while low < high {
            let middle = (low + high) / 2
            if holds(middle) { high = middle } else { low = middle + 1 }
        }
        return low
    }

    private func rebuild() {
        guard stale else { return }
        stale = false
        if belows.count != heights.count { belows = Array(repeating: 0, count: heights.count) }
        if guessFollows {
            let guess = guess
            for index in heights.indices where !known[index] { heights[index] = guess }
        }
        var sum = bottomInset
        for index in heights.indices.reversed() {
            belows[index] = sum
            sum += heights[index]
        }
        all = sum + topInset
    }

    /// Rows that left the list (another stretch of a chat was loaded) are forgotten once they outnumber those in it.
    private func forgetRowsGone() {
        guard measured.count + guessed.count > ids.count * 2 + 64 else { return }
        measured = measured.filter { places[$0.key] != nil }
        guessed = guessed.filter { places[$0.key] != nil }
        measuredSum = measured.values.reduce(0, +)
    }
}

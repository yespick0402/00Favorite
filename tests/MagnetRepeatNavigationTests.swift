import Foundation
import CoreGraphics

@main
struct MagnetRepeatNavigationTests {
    typealias G = FavoriteRepeatSnapGeometry

    // Simulates AX clamping a move when the existing window is too large, and
    // clamping growth to the current display's available space.
    final class Window {
        var frame: CGRect
        let screens: [CGRect]
        var operations: [String] = []
        var denyAll = false
        var blockFirstLanding = false
        var moveCalls = 0
        init(_ frame: CGRect, screens: [CGRect]) {
            self.frame = frame
            self.screens = screens
        }
        func screen(for rect: CGRect) -> CGRect? {
            screens.first { $0.contains(CGPoint(x: rect.midX, y: rect.midY)) }
        }
        func resize(_ size: CGSize) -> Bool {
            operations.append("size")
            guard !denyAll, let screen = screen(for: frame) else { return false }
            let w = max(1, min(size.width, screen.maxX - frame.minX))
            let h = max(1, min(size.height, frame.maxY - screen.minY))
            frame = CGRect(x: frame.minX, y: frame.maxY - h, width: w, height: h)
            return true
        }
        func move(_ point: CGPoint) -> Bool {
            operations.append("move")
            moveCalls += 1
            guard !denyAll else { return false }
            if blockFirstLanding && moveCalls <= 2 { return false }
            // AX's top-left coordinate, sampled just inside the requested screen.
            let p = CGPoint(x: point.x + 0.5, y: point.y - 0.5)
            guard let screen = screens.first(where: { $0.contains(p) }),
                  frame.width <= screen.width, frame.height <= screen.height else { return false }
            let x = min(max(point.x, screen.minX), screen.maxX - frame.width)
            let y = min(max(point.y - frame.height, screen.minY), screen.maxY - frame.height)
            frame = CGRect(x: x, y: y, width: frame.width, height: frame.height)
            return true
        }
        func place(_ target: CGRect, screen: CGRect, edge: G.Edge) -> G.Placement {
            G.place(current: frame, target: target, visible: screen, edge: edge,
                    belongsToDisplay: { self.screen(for: $0) == screen },
                    read: { self.frame }, resize: { self.resize($0) }, move: { self.move($0) })
        }
    }

    static func main() {
        let main = CGRect(x: 70, y: 0, width: 2938, height: 1668)
        let lower = CGRect(x: 250, y: -1440, width: 2560, height: 1440)
        let left = CGRect(x: 70, y: 0, width: 1469, height: 1668)
        let right = CGRect(x: 1539, y: 0, width: 1469, height: 1668)
        let bottom = CGRect(x: 70, y: 0, width: 2938, height: 834)
        let top = CGRect(x: 70, y: 834, width: 2938, height: 834)
        let incoming = CGRect(x: 250, y: -720, width: 2560, height: 720)
        for side in [left, right] {
            let w = Window(side, screens: [main, lower])
            precondition(!G.canAdvance(previous: nil, layout: 4, display: main, visible: main,
                requested: bottom, current: side, geometricallySnapped: false, edge: .bottom))
            let first = w.place(bottom, screen: main, edge: .bottom)
            precondition(first.accepted && first.staged && w.frame == bottom)
            precondition(w.operations.first == "size", "same-screen vertical shrink before movement")
            let record = G.State(layout: 4, display: main, visible: main, requested: bottom, actual: w.frame)
            precondition(G.canAdvance(previous: record, layout: 4, display: main, visible: main,
                requested: bottom, current: w.frame, geometricallySnapped: true, edge: .bottom))
            let second = w.place(incoming, screen: lower, edge: .top)
            precondition(second.accepted && w.frame == incoming, "second press crosses to smaller lower display")
            for _ in 0..<10 {
                precondition(w.place(bottom, screen: main, edge: .bottom).accepted && w.frame == bottom)
                precondition(w.place(incoming, screen: lower, edge: .top).accepted && w.frame == incoming)
            }
            let up = Window(side, screens: [main, lower])
            precondition(up.place(top, screen: main, edge: .top).accepted && up.frame == top)
        }
        for start in [top, bottom] {
            let w = Window(start, screens: [main, lower])
            precondition(w.place(left, screen: main, edge: .left).accepted && w.frame == left)
            let r = Window(start, screens: [main, lower])
            precondition(r.place(right, screen: main, edge: .right).accepted && r.frame == right)
        }
        let delayed = G.State(layout: 4, display: main, visible: main, requested: bottom,
                              actual: left, pending: true)
        precondition(!G.canAdvance(previous: delayed, layout: 4, display: main, visible: main,
            requested: bottom, current: left, geometricallySnapped: false, edge: .bottom))
        precondition(G.canAdvance(previous: delayed, layout: 4, display: main, visible: main,
            requested: bottom, current: bottom, geometricallySnapped: true, edge: .bottom))
        precondition(!G.canAdvance(previous: delayed, layout: 4, display: lower, visible: lower,
            requested: bottom, current: bottom, geometricallySnapped: true, edge: .bottom))
        let denied = Window(left, screens: [main, lower])
        denied.denyAll = true
        let failed = denied.place(bottom, screen: main, edge: .bottom)
        precondition(!failed.accepted && !failed.didWrite && failed.attempts == 2)
        let retry = Window(bottom, screens: [main, lower])
        retry.blockFirstLanding = true
        let secondAttempt = retry.place(incoming, screen: lower, edge: .top)
        precondition(secondAttempt.accepted && secondAttempt.attempts == 2 && retry.frame == incoming)
        print("S5R2 orthogonal transitions, second-press crossing, 20 repeated mixed-display moves, delayed verification and bounded retry: PASS")
    }
}

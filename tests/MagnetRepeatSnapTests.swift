import Foundation
import CoreGraphics

@main
struct MagnetRepeatSnapTests {
    static func main() {
        typealias G = FavoriteRepeatSnapGeometry
        let display = CGRect(x: 0, y: 0, width: 3008, height: 1692)
        let visible = CGRect(x: 70, y: 0, width: 2938, height: 1668)
        let above = CGRect(x: 250, y: 1692, width: 2560, height: 1440)
        let target = CGRect(x: 70, y: 0, width: 2938, height: 834)
        // Chrome-like app accepts a constrained size (more than 24pt away).
        let actual = CGRect(x: 70, y: 0, width: 2900, height: 900)
        let state = G.State(layout: 4, display: display, visible: visible, requested: target, actual: actual)
        func advance(_ current: CGRect, layout: Int = 4, geometryMatch: Bool = false,
                     screen: CGRect? = nil, usable: CGRect? = nil, request: CGRect? = nil) -> Bool {
            G.canAdvance(previous: state, layout: layout, display: screen ?? display, visible: usable ?? visible,
                         requested: request ?? target, current: current, geometricallySnapped: geometryMatch)
        }
        precondition(G.isAccepted(actual, target: target, visible: visible, edge: .bottom))
        precondition(advance(actual), "recorded constrained size must advance")
        precondition(advance(actual.offsetBy(dx: 2, dy: 2)), "small rounding allowed")
        precondition(!advance(actual.offsetBy(dx: 15, dy: 0)), "manual move invalidates")
        precondition(!advance(CGRect(x: 70, y: 0, width: 2900, height: 940)), "manual resize invalidates")
        precondition(!advance(target, geometryMatch: true), "manual change must re-align first")
        precondition(!advance(actual, screen: above), "display rearrangement invalidates")
        precondition(!advance(actual, usable: visible.insetBy(dx: 30, dy: 0)), "Dock or work area change invalidates")
        precondition(!advance(actual, request: target.insetBy(dx: 20, dy: 0)), "custom layout change invalidates")
        precondition(advance(actual, layout: 3, geometryMatch: true), "different half uses existing geometry fallback")
        precondition(!advance(actual, layout: 3), "different half does not reuse old record")
        precondition(G.canAdvance(previous: nil, layout: 4, display: display, visible: visible,
                                  requested: target, current: target, geometricallySnapped: true))
        precondition(!G.canAdvance(previous: nil, layout: 4, display: display, visible: visible,
                                  requested: target, current: actual, geometricallySnapped: false))
        let upper = CGRect(x: 250, y: 2412, width: 2560, height: 720)
        precondition(G.stagingSize(current: actual, target: upper) == CGSize(width: 2560, height: 720))
        precondition(G.stagingSize(current: target, target: CGRect(x: 0, y: 0, width: 4000, height: 2000)) == nil)
        let top = CGRect(x: 70, y: 834, width: 2938, height: 834)
        let tall = G.anchoredFrame(target: top, actualSize: CGSize(width: 2938, height: 900), visible: visible, edge: .top)
        precondition(tall.maxY == top.maxY && tall.height == 900)
        precondition(G.isAccepted(tall, target: top, visible: visible, edge: .top))
        let right = CGRect(x: 1539, y: 0, width: 1469, height: 1668)
        let wide = G.anchoredFrame(target: right, actualSize: CGSize(width: 1700, height: 1668), visible: visible, edge: .right)
        precondition(wide.maxX == right.maxX && wide.width == 1700)
        let left = CGRect(x: 70, y: 0, width: 1469, height: 1668)
        let leftWide = G.anchoredFrame(target: left, actualSize: CGSize(width: 1700, height: 1668), visible: visible, edge: .left)
        precondition(leftWide.minX == left.minX && leftWide.width == 1700)
        let oversized = G.anchoredFrame(target: top, actualSize: CGSize(width: 4000, height: 2000), visible: visible, edge: .top)
        precondition(oversized.minX == visible.minX && oversized.maxY == visible.maxY)
        precondition(!G.isAccepted(tall.offsetBy(dx: 200, dy: 0), target: top, visible: visible, edge: .top))
        precondition(!G.isAccepted(.zero, target: top, visible: visible, edge: .top))
        print("S5R1 constrained repeat, manual invalidation, staging and all-edge anchoring: PASS")
    }
}

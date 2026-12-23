import Foundation

@main
struct MagnetDragIsolationTests {
    static func main() {
        let initial = CGRect(x: 100, y: 100, width: 800, height: 600)
        let down = CGPoint(x: 300, y: 120)
        precondition(FavoriteDragGeometry.titleCandidate(down, in: initial))
        precondition(!FavoriteDragGeometry.titleCandidate(CGPoint(x: 300, y: 350), in: initial))
        precondition(!FavoriteDragGeometry.titleCandidate(CGPoint(x: 120, y: 120), in: initial))
        let moved = initial.offsetBy(dx: 50, dy: -30)
        let pointer = CGPoint(x: 350, y: 90)
        precondition(FavoriteDragGeometry.confirmsMove(original: initial, current: moved, down: down, pointer: pointer))
        precondition(!FavoriteDragGeometry.confirmsMove(original: initial, current: initial, down: down, pointer: pointer))
        precondition(!FavoriteDragGeometry.confirmsMove(original: initial, current: moved, down: down, pointer: CGPoint(x: 250, y: 150)))
        precondition(!FavoriteDragGeometry.confirmsMove(original: initial, current: CGRect(x: 150, y: 70, width: 900, height: 600), down: down, pointer: pointer))
        precondition(!FavoriteDragGeometry.confirmsMove(original: initial, current: initial.offsetBy(dx: 2, dy: 2), down: down, pointer: CGPoint(x: 302, y: 122)))
        let above = initial.offsetBy(dx: -1200, dy: -1000)
        precondition(FavoriteDragGeometry.confirmsMove(original: initial, current: above, down: down, pointer: CGPoint(x: -900, y: -880)))
        precondition(FavoriteDragGeometry.cocoa(above, primaryTop: 1080) == CGRect(x: -1100, y: 1380, width: 800, height: 600))
        precondition(FavoriteDragGeometry.sameFrame(initial, initial.offsetBy(dx: 3, dy: 2)))
        precondition(!FavoriteDragGeometry.sameFrame(initial, moved))
        print("PASS: title/content isolation, stationary drag, real movement, wrong direction, resize rejection, jitter, negative display coordinates, AX frame matching")
    }
}

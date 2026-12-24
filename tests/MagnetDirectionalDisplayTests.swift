import Foundation
import CoreGraphics

@main
struct MagnetDirectionalDisplayTests {
    static func main() {
        typealias D = FavoriteDisplayGeometry.Direction
        let center = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let left = CGRect(x: -2560, y: -100, width: 2560, height: 1440)
        let right = CGRect(x: 1920, y: 100, width: 1600, height: 900)
        let above = CGRect(x: 350, y: 1080, width: 2560, height: 1440)
        let below = CGRect(x: -250, y: -900, width: 1600, height: 900)
        let frames = [center, left, right, above, below]
        func check(_ source: CGRect, _ direction: D, _ expected: Int?, _ screens: [CGRect]? = nil,
                   file: StaticString = #file, line: UInt = #line) {
            let got = FavoriteDisplayGeometry.neighborIndex(from: source, frames: screens ?? frames, direction: direction)
            precondition(got == expected, "Expected \(String(describing: expected)), got \(String(describing: got))", file: file, line: line)
        }
        check(center, .left, 1); check(center, .right, 2)
        check(center, .up, 3); check(center, .down, 4)
        check(above, .down, 0); check(below, .up, 0)
        check(left, .right, 0); check(right, .left, 0)
        check(center, .up, nil, [center])
        check(above, .up, nil); check(below, .down, nil)
        check(center, .right, nil, [center, above])
        let diagonal = CGRect(x: 1920, y: 1080, width: 1920, height: 1080)
        check(center, .up, nil, [center, diagonal])
        check(center, .right, nil, [center, diagonal])
        let gridTop = CGRect(x: 0, y: 1080, width: 1920, height: 1080)
        let gridRight = CGRect(x: 1920, y: 0, width: 1920, height: 1080)
        let grid = [center, gridTop, gridRight, diagonal]
        check(center, .up, 1, grid); check(center, .right, 2, grid)
        check(gridTop, .right, 3, grid); check(diagonal, .down, 2, grid)
        let distant = CGRect(x: 0, y: 1200, width: 1920, height: 1080)
        check(center, .up, 2, [center, distant, gridTop])
        let narrow = CGRect(x: 0, y: 1080, width: 500, height: 1080)
        check(center, .up, 2, [center, narrow, gridTop])
        let nearRounded = CGRect(x: 0, y: 1079.5, width: 1920, height: 1080)
        check(center, .up, 1, [center, nearRounded])
        print("S5 directional display geometry: PASS")
    }
}

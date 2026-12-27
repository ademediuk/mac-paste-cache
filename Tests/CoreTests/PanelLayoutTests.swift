import Core
import XCTest

final class PanelLayoutTests: XCTestCase {
    /// A second screen to the left of and below the main one.
    private let screen = CGRect(x: -1000, y: -500, width: 1000, height: 800)
    private let size = CGSize(width: 400, height: 300)

    private func frame(_ placement: PanelPlacement, pointer: CGPoint = .zero) -> CGRect {
        PanelLayout.frame(placement: placement, size: size, visibleFrame: screen, pointer: pointer)
    }

    func testNinePlaces() {
        let expected: [(PanelPlacement, CGFloat, CGFloat)] = [
            (.topLeft, -988, -12), (.top, -700, -12), (.topRight, -412, -12),
            (.left, -988, -250), (.center, -700, -250), (.right, -412, -250),
            (.bottomLeft, -988, -488), (.bottom, -700, -488), (.bottomRight, -412, -488),
        ]
        for (placement, x, y) in expected {
            XCTAssertEqual(frame(placement).origin, CGPoint(x: x, y: y), placement.rawValue)
        }
    }

    func testPointerPlacementHangsBelowPointer() {
        XCTAssertEqual(frame(.pointer, pointer: CGPoint(x: -800, y: 100)).origin, CGPoint(x: -800, y: -200))
    }

    func testPointerInCornersKeepsPanelOnScreen() {
        for x in [screen.minX, screen.maxX] {
            for y in [screen.minY, screen.maxY] {
                XCTAssertTrue(screen.contains(frame(.pointer, pointer: CGPoint(x: x, y: y))))
            }
        }
    }

    func testPanelLargerThanScreenIsShrunk() {
        for placement in PanelPlacement.allCases {
            let frame = PanelLayout.frame(
                placement: placement,
                size: CGSize(width: 5000, height: 5000),
                visibleFrame: screen,
                pointer: CGPoint(x: -10, y: -10)
            )
            XCTAssertTrue(screen.contains(frame), placement.rawValue)
        }
    }

    func testHeight() {
        func height(_ entries: Int, visible: Int) -> CGFloat {
            PanelLayout.height(entryCount: entries, visibleItems: visible, rowHeight: 28, spacing: 2, padding: 6)
        }
        XCTAssertEqual(height(100, visible: 10), 310)
        XCTAssertEqual(height(5, visible: 10), 160)
        XCTAssertEqual(height(0, visible: 10), 100, "room for the empty message")
    }

    func testWindowFitsSmallScreen() {
        let window = CGRect(x: -900, y: -400, width: 540, height: 628)
        let frame = WindowLayout.frame(resizing: window, to: CGSize(width: 640, height: 900), visibleFrame: screen)
        XCTAssertEqual(frame, CGRect(x: -900, y: -500, width: 640, height: 800))
    }

    func testWindowKeepsTopLeftCorner() {
        let window = CGRect(x: -900, y: 0, width: 300, height: 200)
        let frame = WindowLayout.frame(resizing: window, to: CGSize(width: 400, height: 300), visibleFrame: screen)
        XCTAssertEqual(frame, CGRect(x: -900, y: -100, width: 400, height: 300))
    }

    private func customFrame(_ position: PanelPosition?, size: CGSize) -> CGRect {
        PanelLayout.frame(
            placement: .custom, size: size, visibleFrame: screen, pointer: .zero, position: position
        )
    }

    func testDraggedPanelReturnsToItsPlace() throws {
        let dragged = CGRect(x: -777, y: -100, width: 400, height: 300)
        let position = try XCTUnwrap(PanelLayout.position(of: dragged, in: screen))
        XCTAssertEqual(customFrame(position, size: size), dragged)
        // With more entries the panel grows downwards.
        let taller = customFrame(position, size: CGSize(width: 400, height: 350))
        XCTAssertEqual(taller, CGRect(x: -777, y: -150, width: 400, height: 350))
    }

    func testPanelDroppedOffScreenIsBroughtBack() throws {
        for origin in [CGPoint(x: -5000, y: -5000), CGPoint(x: 5000, y: 5000)] {
            let position = try XCTUnwrap(PanelLayout.position(of: CGRect(origin: origin, size: size), in: screen))
            XCTAssertTrue(screen.contains(customFrame(position, size: size)))
        }
    }

    func testCustomPlacementWithoutPositionIsCentered() {
        XCTAssertEqual(customFrame(nil, size: size), frame(.center))
    }

    func testPositionOutsideScreenIsRejected() {
        XCTAssertNotNil(PanelPosition(x: 0, y: 1))
        for (x, y) in [(-0.1, 0.5), (0.5, 1.1), (.nan, 0.5)] {
            XCTAssertNil(PanelPosition(x: x, y: y))
        }
        XCTAssertNil(PanelLayout.position(of: CGRect(origin: .zero, size: size), in: .zero))
    }
}

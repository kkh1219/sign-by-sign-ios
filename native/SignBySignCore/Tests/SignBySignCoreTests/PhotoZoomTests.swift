import XCTest
@testable import SignBySignCore

final class PhotoZoomTests: XCTestCase {
    func testZoomClampsScaleAndReturnsToCenteredPhoto() {
        let viewport = PhotoViewport(width: 300, height: 600, imageWidth: 1200, imageHeight: 800)
        let zoomed = PhotoZoomState().zoom(to: 99, in: viewport)
        XCTAssertEqual(zoomed.scale, 5)
        let panned = zoomed.pan(byX: 1000, y: -1000, in: viewport)
        XCTAssertGreaterThan(panned.x, 0)
        XCTAssertLessThan(panned.y, 0)
        XCTAssertEqual(panned.zoom(to: 1, in: viewport), PhotoZoomState())
    }

    func testPanIsClampedToActualFittedImageAndIgnoresInvalidValues() {
        let viewport = PhotoViewport(width: 300, height: 600, imageWidth: 1200, imageHeight: 800)
        let zoomed = PhotoZoomState().zoom(to: 2, in: viewport)
        let moved = zoomed.pan(byX: 1000, y: 1000, in: viewport)
        XCTAssertEqual(moved.x, 150)
        XCTAssertEqual(moved.y, 0) // The wide image is still shorter than the screen.
        XCTAssertEqual(moved.pan(byX: .nan, y: .infinity, in: viewport), moved)
        XCTAssertEqual(moved.zoom(to: .nan, in: viewport), moved)
    }

    func testInvalidViewportCannotProduceInfiniteOffsets() {
        let invalid = PhotoViewport(width: 0, height: 0, imageWidth: 0, imageHeight: 0)
        let moved = PhotoZoomState().zoom(to: 3, in: invalid)
            .pan(byX: 999, y: 999, in: invalid)
        XCTAssertEqual(moved.x, 0)
        XCTAssertEqual(moved.y, 0)
    }
}

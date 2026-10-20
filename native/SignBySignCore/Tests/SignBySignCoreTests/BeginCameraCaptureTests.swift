import Foundation
import XCTest
@testable import SignBySignCore

@MainActor
final class BeginCameraCaptureTests: XCTestCase {
    func testUnavailableCameraNeverRequestsPermission() async {
        let access = StubCameraAccess(available: false, permission: .notDetermined)
        let outcome = await BeginCameraCapture(access: access).execute()
        XCTAssertEqual(outcome, .unavailable)
        XCTAssertEqual(access.requestCount, 0)
    }

    func testPermissionIsRequestedOnlyWhenCameraActionRuns() async {
        let access = StubCameraAccess(available: true, permission: .notDetermined, grantsRequest: true)
        _ = BeginCameraCapture(access: access)
        XCTAssertEqual(access.requestCount, 0)
        let outcome = await BeginCameraCapture(access: access).execute()
        XCTAssertEqual(outcome, .ready)
        XCTAssertEqual(access.requestCount, 1)
    }

    func testDeniedAndRestrictedAccessCannotOpenCamera() async {
        for permission in [CameraPermission.denied, .restricted] {
            let access = StubCameraAccess(available: true, permission: permission)
            let outcome = await BeginCameraCapture(access: access).execute()
            XCTAssertEqual(outcome, .denied)
            XCTAssertEqual(access.requestCount, 0)
        }
        let rejected = StubCameraAccess(available: true, permission: .notDetermined,
                                        grantsRequest: false)
        let outcome = await BeginCameraCapture(access: rejected).execute()
        XCTAssertEqual(outcome, .denied)
        XCTAssertEqual(rejected.requestCount, 1)
    }

    func testAuthorizedCameraSkipsPermissionPrompt() async {
        let access = StubCameraAccess(available: true, permission: .authorized)
        let outcome = await BeginCameraCapture(access: access).execute()
        XCTAssertEqual(outcome, .ready)
        XCTAssertEqual(access.requestCount, 0)
    }

    func testPreviewCanBeDiscardedWithoutKeepingPhotoBytes() throws {
        var flow = CapturePhotoFlow()
        try flow.accept(Data([0xFF, 0xD8]), source: .library)
        XCTAssertEqual(flow.preview?.source, .library)
        XCTAssertEqual(flow.preview?.data.count, 2)
        flow.discard()
        XCTAssertNil(flow.preview)
        XCTAssertThrowsError(try flow.accept(Data(), source: .camera))
        XCTAssertNil(flow.preview)
    }
}

@MainActor
private final class StubCameraAccess: CameraAccessProviding {
    let available: Bool
    let permission: CameraPermission
    let grantsRequest: Bool
    var requestCount = 0

    init(available: Bool, permission: CameraPermission, grantsRequest: Bool = false) {
        self.available = available
        self.permission = permission
        self.grantsRequest = grantsRequest
    }

    func isAvailable() -> Bool { available }
    func authorizationStatus() -> CameraPermission { permission }
    func requestAccess() async -> Bool {
        requestCount += 1
        return grantsRequest
    }
}

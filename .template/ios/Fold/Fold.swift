import XCTest

/// Brings the app that is already running to the front, without starting it again, and sets the hinge.
@MainActor
final class Fold: XCTestCase {
    func testFold() throws {
        let environment = ProcessInfo.processInfo.environment
        let app = XCUIApplication(bundleIdentifier: try XCTUnwrap(environment["APP"]))
        let degrees = try XCTUnwrap(environment["DEGREES"].flatMap(Double.init))
        let hinge = try XCTUnwrap(XCUIDevice.shared.hinge, "This simulator has no hinge.")
        XCTAssertNotEqual(app.state, .notRunning, "The app isn't running.")
        app.activate()
        XCUIDevice.shared.orientation = .portrait
        let angle = degrees * .pi / 180
        hinge.angle = angle
        // It takes a moment, as a real one does.
        for _ in 0..<20 where abs(hinge.angle - angle) > 0.1 { Thread.sleep(forTimeInterval: 0.5) }
        XCTAssertEqual(hinge.angle, angle, accuracy: 0.1, "The hinge didn't move.")
    }
}

import XCTest

final class OfflineGamesUITestsLaunchTests: XCTestCase {
    @MainActor func testLaunch() throws {
        let app = XCUIApplication()
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_STORAGE"] = "OfflineGamesUITests.\(UUID().uuidString)"
        app.launch()
        XCTAssertTrue(app.buttons["game.sudoku"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["game.military"].exists)
        XCTAssertTrue(app.buttons["game.tetris"].exists)
        XCTAssertTrue(app.buttons["game.doudizhu"].exists)
        XCTAssertTrue(app.buttons["game.spider"].exists)
        XCTAssertTrue(app.buttons["game.klondike"].exists)
        XCTAssertTrue(app.buttons["game.town"].exists)
        XCTAssertTrue(app.buttons["game.runner"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Arcade"; screenshot.lifetime = .keepAlways; add(screenshot)
    }
}

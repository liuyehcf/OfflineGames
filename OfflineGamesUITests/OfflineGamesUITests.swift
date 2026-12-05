import XCTest

final class OfflineGamesUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    func testSudokuInputPersistsAcrossRelaunch() throws {
        let app = launchApp()
        XCTAssertTrue(app.buttons["game.sudoku"].waitForExistence(timeout: 10))
        app.buttons["game.sudoku"].tap()
        let empty = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "sudoku.cell.", "空格")).firstMatch
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        let identifier = empty.identifier
        empty.tap(); app.buttons["sudoku.number.5"].tap()
        XCTAssertTrue(app.buttons[identifier].label.contains("5"))
        attach(app, name: "Sudoku")
        app.terminate(); app.launch(); app.buttons["game.sudoku"].tap()
        XCTAssertTrue(app.buttons[identifier].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons[identifier].label.contains("5"))
    }

    @MainActor
    func testTetrisDropAndAutomaticPause() throws {
        let app = launchApp()
        app.buttons["game.tetris"].tap()
        XCTAssertTrue(app.buttons["tetris.start"].waitForExistence(timeout: 5))
        app.buttons["tetris.start"].tap()
        XCTAssertTrue(app.buttons["tetris.drop"].isEnabled)
        let board = app.descendants(matching: .any)["tetris.board"]
        let originalRow = try XCTUnwrap(board.value as? String)
        let falls = expectation(for: NSPredicate(format: "value != %@", originalRow), evaluatedWith: board)
        wait(for: [falls], timeout: 5)
        app.buttons["tetris.drop"].tap()
        attach(app, name: "Tetris")
        app.buttons["暂停"].tap()
        XCTAssertTrue(app.buttons["tetris.start"].exists)
        XCTAssertFalse(app.buttons["tetris.drop"].isEnabled)
        app.terminate(); app.launch(); app.buttons["game.tetris"].tap()
        XCTAssertTrue(app.buttons["tetris.start"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["tetris.drop"].isEnabled)
    }

    @MainActor
    func testMilitaryDeploymentMoveAndAITurns() throws {
        let app = launchApp()
        app.buttons["game.military"].tap()
        XCTAssertTrue(app.buttons["military.start"].waitForExistence(timeout: 5))
        app.buttons["military.start"].tap()
        app.buttons["military.cell.6.11"].tap()
        let destination = app.buttons.matching(NSPredicate(format: "value == %@", "可移动到此处")).firstMatch
        XCTAssertTrue(destination.waitForExistence(timeout: 5))
        destination.tap()
        XCTAssertTrue(app.staticTexts["第 5 手"].waitForExistence(timeout: 15))
        attach(app, name: "Military")
        app.buttons["military.zoom"].tap()
        attach(app, name: "Military Zoom")
    }

    @MainActor private func attach(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    @MainActor private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_STORAGE"] = "OfflineGamesUITests.\(UUID().uuidString)"
        app.launch()
        return app
    }
}

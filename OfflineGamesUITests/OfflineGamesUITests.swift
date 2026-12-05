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

    @MainActor
    func testMilitaryCapturesBothSideOpponents() throws {
        for targetX in [5, 11] {
            let app = launchApp(militaryFixture: try captureFixture())
            app.buttons["game.military"].tap()
            let source = app.buttons["military.cell.8.8"]
            XCTAssertTrue(source.waitForExistence(timeout: 5))
            source.tap()
            let target = app.buttons["military.cell.\(targetX).8"]
            XCTAssertEqual(target.value as? String, "可攻击")
            target.tap()
            attach(app, name: "Capture after tapping opponent")
            XCTAssertTrue(target.label.contains("红方"), "点击敌方棋子后应完成进攻，而不是取消选择")
            XCTAssertTrue(target.label.contains("司令"))
            app.terminate()
        }
    }

    @MainActor
    func testMilitaryBombAttacksScreenshotCorner() throws {
        func piece(_ owner: Int, _ kind: Int, _ x: Int, _ y: Int) -> [String: Any] {
            ["id": UUID().uuidString, "owner": owner, "kind": kind, "position": ["x": x, "y": y], "revealed": false]
        }
        let pieces = [piece(0, 11, 10, 12), piece(1, 2, 11, 10), piece(0, 2, 6, 15),
                      piece(0, 0, 7, 16), piece(1, 0, 16, 9), piece(2, 0, 9, 0), piece(3, 0, 0, 7)]
        let state: [String: Any] = ["pieces": pieces, "phase": "playing", "currentPlayer": 0,
                                  "eliminated": [false, false, false, false], "ply": 0, "quietMoves": 0,
                                  "message": "轮到你行棋", "log": [], "recentMoves": []]
        let fixture = String(decoding: try JSONSerialization.data(withJSONObject: state), as: UTF8.self)
        let app = launchApp(militaryFixture: fixture); app.buttons["game.military"].tap()
        let bomb = app.buttons["military.cell.10.12"], target = app.buttons["military.cell.11.10"]
        XCTAssertTrue(bomb.waitForExistence(timeout: 5)); bomb.tap()
        XCTAssertEqual(target.value as? String, "可攻击")
        attach(app, name: "Bomb corner attack")
        target.tap()
        XCTAssertTrue(bomb.label.contains("空站")); XCTAssertTrue(target.label.contains("空站"))
    }

    @MainActor
    func testMilitaryClassicAndSavedLayouts() throws {
        let app = launchApp(); app.buttons["game.military"].tap()
        app.buttons["military.layouts"].tap()
        app.buttons["military.layout.flying-flowers"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "已使用「飞花逐月」")).firstMatch.waitForExistence(timeout: 5))
        app.buttons["military.saveLayout"].tap()
        let name = app.alerts.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5)); name.tap(); name.typeText("My Layout")
        app.alerts.buttons["保存"].tap()
        app.terminate(); app.launch(); app.buttons["game.military"].tap(); app.buttons["military.layouts"].tap()
        app.swipeUp(); app.swipeUp(); app.swipeUp()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "My Layout")).firstMatch.exists)
    }

    @MainActor
    func testDoudizhuBiddingPlayingAndRestore() throws {
        let app = launchApp(); openGame(app, identifier: "game.doudizhu")
        app.buttons["doudizhu.bid.3"].tap()
        let count = app.staticTexts["doudizhu.handCount"]
        XCTAssertTrue(count.waitForExistence(timeout: 5)); let before = count.label
        app.buttons["doudizhu.hint"].tap(); XCTAssertTrue(app.buttons["doudizhu.play"].isEnabled)
        app.buttons["doudizhu.play"].tap()
        XCTAssertNotEqual(count.label, before)
        let after = count.label; attach(app, name: "Doudizhu")
        app.terminate(); app.launch(); openGame(app, identifier: "game.doudizhu")
        XCTAssertEqual(app.staticTexts["doudizhu.handCount"].label, after)
    }

    @MainActor
    func testSpiderDealUndoAndRestore() throws {
        let app = launchApp(); openGame(app, identifier: "game.spider")
        let moves = app.descendants(matching: .any)["spider.moves"]
        XCTAssertTrue(moves.waitForExistence(timeout: 5)); let before = moves.label
        app.buttons["spider.deal"].tap(); XCTAssertNotEqual(moves.label, before)
        app.buttons["spider.undo"].tap(); XCTAssertEqual(moves.label, before)
        app.buttons["spider.deal"].tap(); let after = moves.label
        attach(app, name: "Spider")
        app.terminate(); app.launch(); openGame(app, identifier: "game.spider")
        XCTAssertEqual(app.descendants(matching: .any)["spider.moves"].label, after)
    }

    @MainActor
    func testSpiderClickAndDragMoveWholeRun() throws {
        func card(_ id: Int, _ rank: Int) -> [String: Int] { ["id": id, "rank": rank, "suit": 0] }
        let columns = [[card(0, 8), card(1, 7)], [card(2, 9)]] + (3...10).map { [card($0, 13)] }
        let state: [String: Any] = ["mode": 1, "columns": columns, "stock": [], "faceUp": Array(0...10),
                                  "completed": [], "moves": 0, "score": 500, "elapsed": 0, "history": [], "message": "测试连续牌移动"]
        let fixture = String(decoding: try JSONSerialization.data(withJSONObject: state), as: UTF8.self)
        let app = launchApp(spiderFixture: fixture); openGame(app, identifier: "game.spider")
        let source = app.buttons["spider.card.0"], tail = app.buttons["spider.card.1"], target = app.buttons["spider.card.2"]
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        XCTAssertEqual(source.value as? String, "已选择")
        target.tap()
        XCTAssertTrue(source.label.contains("第 2 列")); XCTAssertTrue(tail.label.contains("第 2 列"))
        app.buttons["spider.undo"].tap()
        XCTAssertTrue(source.label.contains("第 1 列"))
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).press(forDuration: 1, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        XCTAssertTrue(source.label.contains("第 2 列")); XCTAssertTrue(tail.label.contains("第 2 列"))
    }

    @MainActor private func openGame(_ app: XCUIApplication, identifier: String) {
        for _ in 0..<4 { if app.buttons[identifier].isHittable { break }; app.swipeUp() }
        app.buttons[identifier].tap()
    }

    private func captureFixture() throws -> String {
        func piece(_ owner: Int, _ kind: Int, _ x: Int, _ y: Int) -> [String: Any] {
            ["id": UUID().uuidString, "owner": owner, "kind": kind, "position": ["x": x, "y": y], "revealed": false]
        }
        let pieces = [piece(0, 9, 8, 8), piece(1, 2, 11, 8), piece(3, 2, 5, 8),
                      piece(0, 0, 7, 16), piece(1, 0, 16, 9), piece(2, 0, 9, 0), piece(3, 0, 0, 7),
                      piece(0, 2, 8, 11), piece(1, 2, 11, 6), piece(2, 2, 8, 5), piece(3, 2, 5, 6)]
        let state: [String: Any] = ["pieces": pieces, "phase": "playing", "currentPlayer": 0,
                                  "eliminated": [false, false, false, false], "ply": 0, "quietMoves": 0,
                                  "message": "轮到你行棋", "log": [], "recentMoves": []]
        return String(decoding: try JSONSerialization.data(withJSONObject: state), as: UTF8.self)
    }

    @MainActor private func attach(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    @MainActor private func launchApp(militaryFixture: String? = nil, spiderFixture: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_STORAGE"] = "OfflineGamesUITests.\(UUID().uuidString)"
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_MILITARY_STATE"] = militaryFixture
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_SPIDER_STATE"] = spiderFixture
        app.launch()
        return app
    }
}

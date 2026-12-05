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
            let captured = expectation(for: NSPredicate(format: "label CONTAINS %@", "红方"), evaluatedWith: target)
            wait(for: [captured], timeout: 4)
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
        let removed = expectation(for: NSPredicate(format: "label CONTAINS %@", "空站"), evaluatedWith: bomb)
        wait(for: [removed], timeout: 4)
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

    @objc @MainActor
    func testMilitaryBattleResultsAndLastMoveSurviveRelaunch() throws {
        for (attack, defense, result) in [(9, 2, "attackerWins"), (1, 9, "defenderWins"), (11, 2, "bothDie")] {
            func piece(_ owner: Int, _ kind: Int, _ x: Int, _ y: Int) -> [String: Any] {
                ["id": UUID().uuidString, "owner": owner, "kind": kind, "position": ["x": x, "y": y], "revealed": false]
            }
            let pieces = [piece(0, attack, 8, 8), piece(1, defense, 11, 8), piece(0, 1, 6, 15),
                          piece(0, 0, 7, 16), piece(1, 0, 16, 9), piece(2, 0, 9, 0), piece(3, 0, 0, 7)]
            let state: [String: Any] = ["pieces": pieces, "phase": "playing", "currentPlayer": 0, "eliminated": [false, false, false, false],
                                      "ply": 0, "quietMoves": 0, "message": "轮到你行棋", "log": [], "recentMoves": []]
            let fixture = String(decoding: try JSONSerialization.data(withJSONObject: state), as: UTF8.self)
            let app = launchApp(militaryFixture: fixture, militaryFreezeAI: true)
            app.buttons["game.military"].tap()
            app.buttons["military.cell.8.8"].tap(); app.buttons["military.cell.11.8"].tap()
            let feedback = app.descendants(matching: .any)["military.moveResult"]
            XCTAssertTrue(feedback.waitForExistence(timeout: 5))
            XCTAssertEqual(feedback.value as? String, result)
            XCTAssertTrue(app.descendants(matching: .any)["military.lastMove"].exists)
            attach(app, name: "Military Result \(result)")
            app.terminate(); app.launchEnvironment.removeValue(forKey: "OFFLINE_GAMES_UI_TEST_MILITARY_STATE"); app.launch()
            app.buttons["game.military"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["military.moveResult"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.descendants(matching: .any)["military.moveResult"].value as? String, result)
            app.terminate()
        }
    }

    @objc @MainActor
    func testMilitaryAnimationSliderPersists() throws {
        let app = launchApp(militaryFreezeAI: true); app.buttons["game.military"].tap()
        app.buttons["military.animationSettings"].tap()
        let duration = app.staticTexts["military.animationDuration"]
        XCTAssertTrue(duration.waitForExistence(timeout: 5)); XCTAssertEqual(duration.label, "0.5 秒")
        app.sliders["military.animationSpeed"].adjust(toNormalizedSliderPosition: 0.9)
        let changed = expectation(for: NSPredicate(format: "label != %@", "0.5 秒"), evaluatedWith: duration)
        wait(for: [changed], timeout: 3)
        let value = duration.label; app.buttons["完成"].tap()
        app.terminate(); app.launch(); app.buttons["game.military"].tap(); app.buttons["military.animationSettings"].tap()
        XCTAssertTrue(app.staticTexts["military.animationDuration"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["military.animationDuration"].label, value)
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
    func testDoudizhuOverlappingHandTapAndSwipeSelection() throws {
        let app = launchApp(doudizhuFixture: try doudizhuFixture())
        openGame(app, identifier: "game.doudizhu")
        let first = app.buttons["doudizhu.card.53"], middle = app.buttons["doudizhu.card.32"], last = app.buttons["doudizhu.card.0"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        let y = first.frame.minY
        first.tap(); XCTAssertEqual(first.value as? String, "已选中")
        XCTAssertLessThan(first.frame.minY, y - 12)
        XCTAssertEqual(app.buttons["doudizhu.card.52"].value as? String, "未选中")
        middle.tap(); last.tap()
        XCTAssertEqual(middle.value as? String, "已选中"); XCTAssertEqual(last.value as? String, "已选中")
        app.buttons["doudizhu.clear"].tap()
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).press(forDuration: 0.05, thenDragTo: middle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)))
        let selected = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND value == %@", "doudizhu.card.", "已选中"))
        XCTAssertEqual(selected.count, 11)
        attach(app, name: "Doudizhu Hand")
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).press(forDuration: 0.05, thenDragTo: middle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)))
        XCTAssertEqual(selected.count, 0)
    }

    @MainActor
    func testDoudizhuRolesMuteAndSpecialPlayEffects() throws {
        for (ids, kind) in [([0, 1, 2, 3], "bomb"), ([0, 1, 2, 4, 5, 6], "tripleStraight"), ([53, 52], "rocket")] {
            let app = launchApp(doudizhuFixture: try doudizhuFixture(hand: ids), effectPreview: true)
            openGame(app, identifier: "game.doudizhu")
            XCTAssertTrue(app.images["doudizhu.avatar.0"].exists || app.otherElements["doudizhu.avatar.0"].exists)
            XCTAssertTrue(app.buttons["doudizhu.sound"].exists)
            app.buttons["doudizhu.sound"].tap(); XCTAssertEqual(app.buttons["doudizhu.sound"].label, "开启音效")
            app.buttons["doudizhu.hint"].tap(); app.buttons["doudizhu.play"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["doudizhu.effect.\(kind)"].waitForExistence(timeout: 3))
            attach(app, name: "Doudizhu \(kind)")
            app.terminate(); app.launch(); openGame(app, identifier: "game.doudizhu")
            XCTAssertEqual(app.buttons["doudizhu.sound"].label, "开启音效")
            app.terminate()
        }
    }

    private func doudizhuFixture(hand ids: [Int] = [53, 52, 48, 49, 44, 45, 40, 41, 36, 37, 32, 33, 28, 29, 24, 20, 16, 12, 8, 0]) throws -> String {
        func card(_ id: Int) -> [String: Int] { ["id": id, "rank": id == 53 ? 17 : id == 52 ? 16 : id / 4 + 3, "suit": id % 4] }
        let remaining = (0..<54).filter { !ids.contains($0) }
        let state: [String: Any] = ["hands": [ids.map(card), Array(remaining.prefix(17)).map(card), Array(remaining.dropFirst(17).prefix(17)).map(card)],
            "bottom": Array(ids.suffix(3)).map(card), "phase": "playing", "currentPlayer": 0, "landlord": 0,
            "highestBid": 3, "highestBidder": 0, "bidsMade": 3, "bids": [3, 0, 0], "lastCards": [],
            "passes": 0, "multiplier": 1, "playCounts": [0, 0, 0], "roundPoints": 0, "actionNumber": 0, "message": "轮到你出牌", "log": []]
        return String(decoding: try JSONSerialization.data(withJSONObject: state), as: UTF8.self)
    }

    @MainActor
    func testSpiderDealUndoAndRestore() throws {
        let app = launchApp(); openGame(app, identifier: "game.spider")
        let moves = app.descendants(matching: .any)["spider.moves"]
        XCTAssertTrue(moves.waitForExistence(timeout: 5)); let before = moves.label
        app.buttons["spider.deal"].tap(); XCTAssertNotEqual(moves.label, before)
        app.buttons["spider.menu"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        app.buttons["撤销"].tap(); XCTAssertEqual(moves.label, before)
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
        app.buttons["spider.menu"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        app.buttons["撤销"].tap()
        XCTAssertTrue(source.label.contains("第 1 列"))
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).press(forDuration: 1, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        XCTAssertTrue(source.label.contains("第 2 列")); XCTAssertTrue(tail.label.contains("第 2 列"))
    }

    @MainActor
    func testKlondikeDrawThreeUndoAndRestore() throws {
        let app = launchApp(); openGame(app, identifier: "game.klondike")
        let stock = app.buttons["klondike.stock"]
        XCTAssertTrue(stock.waitForExistence(timeout: 5)); XCTAssertEqual(stock.value as? String, "剩余 24 张")
        stock.tap(); XCTAssertEqual(stock.value as? String, "剩余 21 张")
        attach(app, name: "XP Solitaire")
        app.buttons["klondike.menu"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); app.buttons["撤销"].tap()
        XCTAssertEqual(stock.value as? String, "剩余 24 张")
        stock.tap(); app.terminate(); app.launch(); openGame(app, identifier: "game.klondike")
        XCTAssertEqual(app.buttons["klondike.stock"].value as? String, "剩余 21 张")
    }

    @MainActor
    func testKlondikeClickDragAndDoubleClickFoundation() throws {
        let app = launchApp(klondikeFixture: try klondikeFixture()); openGame(app, identifier: "game.klondike")
        let queen = app.buttons["klondike.card.24"], jack = app.buttons["klondike.card.36"], king = app.buttons["klondike.card.12"]
        XCTAssertTrue(queen.waitForExistence(timeout: 5))
        queen.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)).tap()
        let selected = expectation(for: NSPredicate(format: "value == %@", "已选择"), evaluatedWith: queen)
        wait(for: [selected], timeout: 3)
        king.tap()
        let moved = expectation(for: NSPredicate(format: "label CONTAINS %@", "第 2 列"), evaluatedWith: queen)
        wait(for: [moved], timeout: 3)
        XCTAssertTrue(queen.label.contains("第 2 列")); XCTAssertTrue(jack.label.contains("第 2 列"))
        app.buttons["klondike.menu"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); app.buttons["撤销"].tap()
        let restored = expectation(for: NSPredicate(format: "label CONTAINS %@", "第 1 列"), evaluatedWith: queen)
        wait(for: [restored], timeout: 3)
        XCTAssertTrue(queen.label.contains("第 1 列"))
        queen.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)).press(forDuration: 1, thenDragTo: king.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        let dragged = expectation(for: NSPredicate(format: "label CONTAINS %@", "第 2 列"), evaluatedWith: queen)
        wait(for: [dragged], timeout: 3)
        XCTAssertTrue(queen.label.contains("第 2 列")); XCTAssertTrue(jack.label.contains("第 2 列"))
        let ace = app.buttons["klondike.card.0"]; ace.doubleTap()
        let collected = expectation(for: NSPredicate(format: "label CONTAINS %@", "收牌区 1"), evaluatedWith: ace)
        wait(for: [collected], timeout: 3)
        XCTAssertTrue(ace.label.contains("收牌区 1"))
        app.terminate(); app.launchEnvironment.removeValue(forKey: "OFFLINE_GAMES_UI_TEST_KLONDIKE_STATE"); app.launch(); openGame(app, identifier: "game.klondike")
        XCTAssertTrue(app.buttons["klondike.card.0"].label.contains("收牌区 1"))
    }

    @MainActor
    func testKlondikeAutomaticFinishShowsVictory() throws {
        let app = launchApp(klondikeFixture: try klondikeFixture(nearWin: true)); openGame(app, identifier: "game.klondike")
        app.buttons["klondike.menu"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); app.buttons["自动完成"].tap()
        XCTAssertTrue(app.staticTexts["恭喜，你赢了！"].waitForExistence(timeout: 12))
        attach(app, name: "XP Solitaire Victory")
    }

    private func klondikeFixture(nearWin: Bool = false) throws -> String {
        func card(_ id: Int) -> [String: Int] { ["id": id, "rank": id % 13 + 1, "suit": id / 13] }
        let tableau = nearWin ? [[12], [25], [38], [51], [], [], []] : [[24, 36], [12], [], [], [], [], []]
        let waste = nearWin ? [] : [0]
        let foundations = nearWin ? (0..<4).map { Array(($0 * 13)..<($0 * 13 + 12)) } : Array(repeating: [], count: 4)
        let used = Set(tableau.flatMap { $0 } + waste + foundations.flatMap { $0 })
        let stock = (0..<52).filter { !used.contains($0) }
        let state: [String: Any] = ["draw": 1, "stock": stock.map(card), "waste": waste.map(card), "tableau": tableau.map { $0.map(card) },
            "foundations": foundations.map { $0.map(card) }, "faceUp": Array(used), "autoFlip": false, "back": "blue",
            "score": nearWin ? 480 : 0, "moves": 0, "recycles": 0, "elapsed": nearWin ? 45 : 0, "started": false,
            "winBonus": 0, "history": [], "message": "红黑交替，按 K 到 A 接牌。"]
        return String(decoding: try JSONSerialization.data(withJSONObject: state), as: UTF8.self)
    }

    @MainActor private func openGame(_ app: XCUIApplication, identifier: String) {
        for _ in 0..<4 { if app.buttons[identifier].isHittable { break }; app.swipeUp() }
        app.buttons[identifier].tap()
    }

    @objc @MainActor
    func testSpiderXPMenuDifficultyAndZoom() throws {
        let app = launchApp(); openGame(app, identifier: "game.spider")
        app.buttons["spider.menu"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        app.buttons["新游戏"].tap(); app.buttons["双花色"].tap()
        let changedMode = expectation(for: NSPredicate(format: "label == %@", "双花色"), evaluatedWith: app.staticTexts["spider.mode"])
        wait(for: [changedMode], timeout: 3)
        XCTAssertEqual(app.staticTexts["spider.mode"].label, "双花色")
        app.buttons["spider.zoom"].tap()
        let enlarged = expectation(for: NSPredicate(format: "label == %@", "缩小牌桌"), evaluatedWith: app.buttons["spider.zoom"])
        wait(for: [enlarged], timeout: 3)
        XCTAssertEqual(app.buttons["spider.zoom"].label, "缩小牌桌")
        app.buttons["spider.zoom"].tap()
        attach(app, name: "XP Spider")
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

    @MainActor private func launchApp(militaryFixture: String? = nil, spiderFixture: String? = nil, doudizhuFixture: String? = nil, effectPreview: Bool = false, klondikeFixture: String? = nil, militaryFreezeAI: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_STORAGE"] = "OfflineGamesUITests.\(UUID().uuidString)"
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_MILITARY_STATE"] = militaryFixture
        if militaryFreezeAI { app.launchEnvironment["OFFLINE_GAMES_UI_TEST_MILITARY_FREEZE_AI"] = "1" }
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_SPIDER_STATE"] = spiderFixture
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_DOUDIZHU_STATE"] = doudizhuFixture
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_KLONDIKE_STATE"] = klondikeFixture
        if effectPreview { app.launchEnvironment["OFFLINE_GAMES_UI_TEST_EFFECT_PREVIEW"] = "1" }
        app.launch()
        return app
    }
}

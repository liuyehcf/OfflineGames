import XCTest

final class OfflineGamesUITests: XCTestCase {
    @MainActor
    func testTowerConfirmReplacementUpdatesCityAndSurvivesRelaunch() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        var lots:[Any]=Array(repeating:NSNull(),count:25)
        lots[12]=["kind":"blue","floors":10,"residents":100,"roof":true]; lots[13]=["kind":"red","floors":12,"residents":55,"roof":false]
        let seed:[String:Any]=["city":["lots":lots],"bestHeight":12,"bestResidents":100,"pending":["kind":"red","floors":20,"residents":195,"roof":true]]
        let app=launchApp(towerFixture:String(decoding:try JSONSerialization.data(withJSONObject:seed),as:UTF8.self));openGame(app,identifier:"game.tower")
        app.buttons["tower.resume"].tap();XCTAssertFalse(app.buttons["tower.lot.0"].isEnabled);app.buttons["tower.lot.13"].tap()
        let confirm=app.buttons["替换"];XCTAssertTrue(confirm.waitForExistence(timeout:4));confirm.tap()
        let population=app.staticTexts["tower.population"]
        let updated=expectation(for:NSPredicate(format:"label CONTAINS %@","295"),evaluatedWith:population)
        wait(for:[updated],timeout:4);attach(app,name:"Tower populated city")
        app.launchEnvironment.removeValue(forKey:"OFFLINE_GAMES_UI_TEST_TOWER_STATE");app.terminate();app.launch();openGame(app,identifier:"game.tower");app.buttons["tower.city"].tap()
        XCTAssertTrue(app.staticTexts["tower.population"].label.contains("295"));XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.buttons["tower.lot.0"].isHittable)
    }

    @MainActor
    func testTowerQuickDropPauseRestoreAndCityConstruction() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .portrait
        let app=launchApp();openGame(app,identifier:"game.tower")
        app.buttons["tower.quick"].tap();let stage=app.descendants(matching:.any)["tower.stage"]
        XCTAssertTrue(stage.waitForExistence(timeout:8));stage.tap()
        let height=app.descendants(matching:.any).matching(identifier:"tower.height").firstMatch
        let landed=expectation(for:NSPredicate(format:"label CONTAINS '1 层'"),evaluatedWith:height);wait(for:[landed],timeout:4)
        attach(app,name:"Tower crane and first floor")
        app.buttons["tower.pause"].tap();XCTAssertTrue(app.buttons["tower.continue"].exists)
        app.terminate();app.launch();openGame(app,identifier:"game.tower");app.buttons["tower.resume"].tap()
        XCTAssertTrue(height.label.contains("1 层"));app.buttons["tower.pause"].tap();app.buttons["放弃这一栋"].tap();XCTAssertTrue(app.buttons["确认放弃"].waitForExistence(timeout:4));app.buttons["确认放弃"].tap()
        app.buttons["tower.city"].tap();XCTAssertTrue(app.buttons["tower.build.blue"].isHittable);XCTAssertFalse(app.buttons["tower.build.gold"].isEnabled)
        attach(app,name:"Tower city lots")
        app.buttons["tower.build.blue"].tap();XCTAssertTrue(stage.waitForExistence(timeout:5))
        XCUIDevice.shared.orientation = .landscapeLeft
        let rotated=expectation(for:NSPredicate { _,_ in stage.frame.width>stage.frame.height },evaluatedWith:stage)
        wait(for:[rotated],timeout:10);stage.tap()
        let cityLanded=expectation(for:NSPredicate(format:"label CONTAINS '1 层'"),evaluatedWith:height)
        wait(for:[cityLanded],timeout:4);attach(app,name:"Tower city construction landscape")
    }

    @MainActor
    func testEndgameHintReplyUndoAndLibrary() throws {
        let app=launchApp();openGame(app,identifier:"game.endgame")
        app.buttons["endgame.hint"].tap()
        XCTAssertTrue(app.staticTexts["endgame.message"].label.contains("兵三进一"))
        app.buttons["endgame.cell.6"].tap()
        XCTAssertTrue(app.staticTexts["endgame.message"].label.contains("黑："))
        app.buttons["悔棋"].tap();app.buttons["endgame.library"].tap()
        app.buttons["endgame.puzzle.jzm-084"].tap()
        XCTAssertTrue(app.staticTexts["炮双兵胜双象"].waitForExistence(timeout:4))
        attach(app,name:"Classical endgame on device")
    }

    @MainActor
    func testHeCharacterPuzzleAvailableOfflineAndRestoresInLandscape() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .portrait
        let app=launchApp();openGame(app,identifier:"game.endgame");app.buttons["endgame.library"].tap()
        app.buttons["endgame.puzzle.taoqing-he-020"].tap();app.buttons["endgame.hint"].tap()
        XCTAssertTrue(app.staticTexts["endgame.message"].label.contains("兵三平四"))
        attach(app,name:"He character endgame opening")
        app.buttons["endgame.cell.23"].tap()
        XCTAssertTrue(app.staticTexts["endgame.message"].label.contains("马7退8"))
        app.terminate();app.launch();openGame(app,identifier:"game.endgame")
        XCUIDevice.shared.orientation = .landscapeLeft
        app.buttons["endgame.hint"].tap();XCTAssertTrue(app.staticTexts["endgame.message"].label.contains("前兵平五"))
        XCTAssertTrue(app.buttons["endgame.cell.89"].isHittable)
    }

    @MainActor
    func testHopHoldReleaseMissAndRestart() throws {
        let app=launchApp();openGame(app,identifier:"game.hop")
        let stage=app.descendants(matching:.any)["hop.stage"]
        XCTAssertTrue(stage.waitForExistence(timeout:8))
        stage.press(forDuration:0.60)
        let score=app.staticTexts["hop.score"]
        let landed=expectation(for:NSPredicate(format:"label != '0'"),evaluatedWith:score)
        wait(for:[landed],timeout:4)
        attach(app,name:"Hop first landing")
        stage.press(forDuration:1.5)
        XCTAssertTrue(app.buttons["hop.retry"].waitForExistence(timeout:4));app.buttons["hop.retry"].tap();XCTAssertEqual(score.label,"0")
    }

    @MainActor
    func testCompactLobbyShowsEveryGameAndKeepsNavigation() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .portrait
        let app=launchApp()
        let identifiers=["sudoku","military","tetris","doudizhu","spider","klondike","town","runner","endgame","hop","tower"]
        XCTAssertTrue(app.buttons["game.runner"].waitForExistence(timeout:10))
        for name in identifiers { XCTAssertTrue(app.buttons["game."+name].isHittable,name) }
        XCTAssertEqual(app.buttons["game.town"].label,"三重镇")
        let first=app.buttons["game.sudoku"].frame
        XCTAssertLessThan(first.width,150);XCTAssertLessThan(first.height,150)
        XCTAssertEqual(first.midY,app.buttons["game.tetris"].frame.midY,accuracy:3)
        XCTAssertGreaterThan(app.buttons["game.doudizhu"].frame.midY,first.midY)
        attach(app,name:"Compact game lobby portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        let window=app.windows.firstMatch
        let rotated=expectation(for:NSPredicate { _,_ in window.frame.width>window.frame.height },evaluatedWith:window)
        wait(for:[rotated],timeout:15)
        for name in identifiers { XCTAssertTrue(app.buttons["game."+name].isHittable,name) }
        XCTAssertEqual(app.buttons["game.sudoku"].frame.midY,app.buttons["game.doudizhu"].frame.midY,accuracy:3)
        XCTAssertEqual(app.buttons["game.spider"].frame.midY,app.buttons["game.sudoku"].frame.midY,accuracy:3)
        XCTAssertEqual(app.buttons["game.klondike"].frame.midY,app.buttons["game.sudoku"].frame.midY,accuracy:3)
        XCTAssertGreaterThan(app.buttons["game.town"].frame.midY,app.buttons["game.sudoku"].frame.midY)
        attach(app,name:"Compact game lobby landscape")
        app.buttons["game.runner"].tap()
        XCTAssertTrue(app.buttons["runner.start"].waitForExistence(timeout:10))
        app.buttons["返回大厅"].tap()
        XCTAssertTrue(app.buttons["game.sudoku"].waitForExistence(timeout:10))
        app.buttons["game.sudoku"].tap()
        XCTAssertTrue(app.buttons["sudoku.cell.0"].waitForExistence(timeout:10))
    }

    @MainActor
    func testTempleRunCameraAfterEightConsecutiveTurns() throws {
        var state=try JSONSerialization.jsonObject(with:Data(runnerFixture(phase:"running").utf8)) as! [String:Any]
        var segments:[[String:Any]]=[],x=0.0,z=0.0,heading=0.0,distance=0.0
        for index in 0..<20 {
            let turn=index<8 ? 1 : -1
            let length=40.0+Double(index)*9
            segments.append(["id":index+1,"start":["x":x,"z":z],"distance":distance,"length":length,"heading":heading,"turn":turn])
            x += sin(heading)*length;z -= cos(heading)*length;heading += Double(turn)*Double.pi/2;distance += length
        }
        state["segments"]=segments;state["hazards"]=[];state["coins"]=[];state["pickups"]=[]
        state["power"]="boost";state["powerTime"]=100;state["turnsMade"]=0
        let fixture=String(decoding:try JSONSerialization.data(withJSONObject:state),as:UTF8.self)
        let app=launchApp(runnerFixture:fixture,runnerButtons:false)
        openGame(app,identifier:"game.runner")
        let scene=app.descendants(matching:.any)["runner.scene"]
        XCTAssertTrue(scene.waitForExistence(timeout:10))
        let turned=expectation(for:NSPredicate { _,_ in
            let text=(scene.value as? String)?.components(separatedBy:"已通过 ").last ?? ""
            return (Int(text.components(separatedBy:" ").first ?? "0") ?? 0)>=8
        },evaluatedWith:scene)
        wait(for:[turned],timeout:35)
        XCTAssertFalse(app.staticTexts["runner.result"].exists)
        attach(app,name:"Temple Run level horizon after eight turns")
        app.buttons["runner.pause"].tap()
    }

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
        XCTAssertTrue(app.buttons["spider.menu"].waitForExistence(timeout: 10))
        XCTAssertTrue(source.waitForExistence(timeout: 10)); XCTAssertTrue(target.waitForExistence(timeout: 10))
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        XCTAssertEqual(source.value as? String, "已选择")
        target.tap()
        XCTAssertTrue(source.label.contains("第 2 列")); XCTAssertTrue(tail.label.contains("第 2 列"))
        app.buttons["spider.menu"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        app.buttons["撤销"].tap()
        XCTAssertTrue(source.label.contains("第 1 列"))
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).press(forDuration: 1, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        let dragged = expectation(for: NSPredicate(format: "label CONTAINS %@", "第 2 列"), evaluatedWith: source)
        wait(for: [dragged], timeout: 3)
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
    func testKlondikeClickAndDoubleClickFoundation() throws {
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

    @MainActor
    func testDoudizhuCounterclockwiseTurnsAndVisiblePasses() throws {
        let app = launchApp(doudizhuFixture: try doudizhuFixture()); openGame(app, identifier: "game.doudizhu")
        XCTAssertTrue(app.staticTexts["doudizhu.direction"].label.contains("你 → 右家 → 左家"))
        app.buttons["doudizhu.card.53"].tap(); app.buttons["doudizhu.card.52"].tap(); app.buttons["doudizhu.play"].tap()
        XCTAssertTrue(app.staticTexts["doudizhu.turn"].label.contains("右家"))
        let right = app.descendants(matching: .any)["doudizhu.action.1"]
        let left = app.descendants(matching: .any)["doudizhu.action.2"]
        let rightPass = expectation(for: NSPredicate(format: "value == %@", "pass"), evaluatedWith: right)
        wait(for: [rightPass], timeout: 6)
        let leftPass = expectation(for: NSPredicate(format: "value == %@", "pass"), evaluatedWith: left)
        wait(for: [leftPass], timeout: 6)
        XCTAssertTrue(right.label.contains("不出")); XCTAssertTrue(left.label.contains("不出"))
        XCTAssertTrue(app.staticTexts["doudizhu.turn"].label.contains("轮到你"))
        XCTAssertTrue(app.descendants(matching: .any)["doudizhu.action.0"].label.contains("大王"))
        attach(app, name: "Dou Dizhu seat actions")
        app.terminate(); app.launchEnvironment.removeValue(forKey: "OFFLINE_GAMES_UI_TEST_DOUDIZHU_STATE"); app.launch(); openGame(app, identifier: "game.doudizhu")
        XCTAssertTrue(app.descendants(matching: .any)["doudizhu.action.1"].label.contains("不出"))
        XCTAssertTrue(app.descendants(matching: .any)["doudizhu.action.2"].label.contains("不出"))
    }

    @MainActor
    func testSudokuCountOnlyHighlightsWithoutEditingSelectedCell() throws {
        let app = launchApp(); openGame(app, identifier: "game.sudoku")
        let empty = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "sudoku.cell.", "空格")).firstMatch
        empty.tap(); let identifier = empty.identifier
        app.buttons["sudoku.number.5"].tap()
        let before = app.buttons[identifier].label
        app.buttons["sudoku.count.7"].tap()
        XCTAssertEqual(app.buttons[identifier].label, before)
        XCTAssertEqual(app.buttons["sudoku.count.7"].value as? String, "正在查看")
        let highlighted = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND value == %@", "sudoku.cell.", "已高亮"))
        XCTAssertGreaterThan(highlighted.count, 0)
        for cell in highlighted.allElementsBoundByIndex { XCTAssertTrue(cell.label.hasSuffix("7")) }
        app.buttons["sudoku.count.7"].tap()
        XCTAssertEqual(highlighted.count, 0)
        XCTAssertEqual(app.buttons[identifier].label, before)
        app.buttons["sudoku.number.6"].tap()
        XCTAssertTrue(app.buttons[identifier].label.hasSuffix("6"), "数字输入仍应写入原先选中的格子")
        attach(app, name: "Sudoku count highlighting")
    }

    @MainActor
    func testAllGamesRotateWithoutHidingControls() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        let games = [("sudoku", "sudoku.number.9", "sudoku.cell.80"),
                     ("military", "military.start", "military.cell.8.16"),
                     ("tetris", "tetris.start", "tetris.left"),
                     ("doudizhu", "doudizhu.card.0", "doudizhu.card.53"),
                     ("spider", "spider.deal", "spider.menu"),
                     ("klondike", "klondike.stock", "klondike.menu")]
        for (game, first, second) in games {
            XCUIDevice.shared.orientation = .portrait
            let app = launchApp(doudizhuFixture: try doudizhuFixture())
            openGame(app, identifier: "game.\(game)")
            XCUIDevice.shared.orientation = .landscapeLeft
            let window = app.windows.firstMatch
            let rotated = expectation(for: NSPredicate { _, _ in let frame = window.frame; return frame.width > frame.height }, evaluatedWith: window)
            wait(for: [rotated], timeout: 15)
            Thread.sleep(forTimeInterval: 1) // Wait for the rotation animation to finish before capturing pixels.
            XCTAssertTrue(app.buttons[first].isHittable, "\(game) 横屏时主要操作应可点击")
            XCTAssertTrue(app.buttons[second].isHittable, "\(game) 横屏时边缘操作应可点击")
            attach(app, name: "\(game) Landscape")
            XCUIDevice.shared.orientation = .landscapeRight
            XCTAssertTrue(app.buttons[first].isHittable)
            XCUIDevice.shared.orientation = .portrait
            XCTAssertTrue(app.buttons[first].isHittable)
            app.terminate()
        }
    }

    @MainActor
    func testVideoTetrisFiveLineClearAndModeSwitch() throws {
        var board = Array(repeating: 0, count: 192)
        for y in 11..<16 { for x in 1..<12 { board[y * 12 + x] = 6 } }
        let fixture: [String: Any] = ["variant": "expanded", "board": board, "current": ["kind": 9, "rotation": 1, "x": -2, "y": 0],
                                    "queue": [1, 2, 3, 4, 5, 6, 7], "usedHold": false, "score": 0, "lines": 0, "gameOver": false]
        let app = launchApp(tetrisFixture: String(decoding: try JSONSerialization.data(withJSONObject: fixture), as: UTF8.self))
        openGame(app, identifier: "game.tetris")
        let field = app.descendants(matching: .any)["tetris.board"]
        XCTAssertTrue(field.label.contains("12×16")); app.buttons["tetris.start"].tap(); app.buttons["tetris.drop"].tap()
        let cleared = expectation(for: NSPredicate(format: "label CONTAINS %@", "已消除 5 行"), evaluatedWith: field)
        wait(for: [cleared], timeout: 3)
        attach(app, name: "Video Tetris five-line clear")
        app.buttons["重新开始"].tap(); app.buttons["经典玩法 · 10×20"].tap()
        XCTAssertTrue(field.label.contains("10×20"))
    }

    @MainActor
    func testTrappedBearsBuildAtTheLastPlacedBearsHome() throws {
        var root=try JSONSerialization.jsonObject(with:Data(townFixture().utf8)) as! [String:Any]
        var position=root["position"] as! [String:Any]
        var board:[Any]=(0..<36).map { ["kind":"rock","id":$0+1,"superObject":false] as [String:Any] }
        for i in [0,6,7] { board[i]=NSNull() }
        for (i,id) in [(8,43),(9,41),(10,42)] { board[i]=["kind":"bear","id":id,"superObject":false,"bearPlacement":["order":id,"cell":i==8 ? 6 : i]] as [String:Any] }
        position["board"]=board;position["serial"]=43;position["current"]="grass";root["position"]=position
        let app=launchApp(townFixture:String(decoding:try JSONSerialization.data(withJSONObject:root),as:UTF8.self))
        XCTAssertEqual(app.buttons["game.town"].label,"三重镇");openGame(app,identifier:"game.town");app.buttons["town.cell.7"].tap()
        let church=app.buttons["town.cell.6"]
        let built=expectation(for:NSPredicate(format:"value == 'church'"),evaluatedWith:church);wait(for:[built],timeout:4)
        XCTAssertEqual(app.buttons["town.cell.8"].value as? String,"empty");app.buttons["town.undo"].tap()
        XCTAssertEqual(church.value as? String,"empty");XCTAssertEqual(app.buttons["town.cell.8"].value as? String,"bear")
    }

    @MainActor
    func testTripleTownMergeStoreUndoAndRestore() throws {
        let app = launchApp(townFixture: try townFixture())
        openGame(app, identifier: "game.town")
        let target = app.buttons["town.cell.8"]
        XCTAssertTrue(target.waitForExistence(timeout: 10));target.tap()
        let merged = expectation(for:NSPredicate(format:"value == %@","bush"),evaluatedWith:target)
        wait(for:[merged],timeout:5)
        XCTAssertEqual(app.buttons["town.cell.1"].value as? String,"empty")
        XCTAssertEqual(app.buttons["town.cell.7"].value as? String,"empty")
        let turn = app.staticTexts["town.turn"].label
        app.buttons["town.cell.0"].tap()
        let stored = expectation(for:NSPredicate(format:"value != %@","empty"),evaluatedWith:app.buttons["town.cell.0"])
        wait(for:[stored],timeout:5)
        XCTAssertEqual(app.staticTexts["town.turn"].label,turn)
        app.buttons["town.undo"].tap()
        XCTAssertEqual(app.buttons["town.cell.0"].value as? String,"empty")
        attach(app,name:"Triple Town classic town")
        app.terminate();app.launchEnvironment.removeValue(forKey:"OFFLINE_GAMES_UI_TEST_TOWN_STATE");app.launch();openGame(app,identifier:"game.town")
        XCTAssertTrue(app.buttons["town.cell.8"].waitForExistence(timeout:10))
        XCTAssertEqual(app.buttons["town.cell.8"].value as? String,"bush")
        app.buttons["town.undo"].tap()
        XCTAssertEqual(app.buttons["town.cell.1"].value as? String,"grass")
        XCTAssertEqual(app.buttons["town.cell.7"].value as? String,"grass")
    }

    @MainActor
    func testTripleTownCrystalShopAndLandscape() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launchApp(townFixture:try townFixture())
        openGame(app,identifier:"game.town")
        XCUIDevice.shared.orientation = .landscapeLeft
        let window=app.windows.firstMatch
        let rotation=expectation(for:NSPredicate { _,_ in let frame=window.frame;return frame.width>frame.height },evaluatedWith:window)
        wait(for:[rotation],timeout:15)
        XCTAssertTrue(app.buttons["town.cell.35"].isHittable)
        XCTAssertTrue(app.buttons["town.shop"].isHittable)
        attach(app,name:"Triple Town Landscape")
        app.buttons["town.shop"].tap()
        XCTAssertTrue(app.buttons["town.buy.crystal"].waitForExistence(timeout:5));app.buttons["town.buy.crystal"].tap()
        XCTAssertTrue(app.staticTexts["town.current"].label.contains("水晶"))
        app.buttons["town.cell.8"].tap()
        let merged=expectation(for:NSPredicate(format:"value == %@","bush"),evaluatedWith:app.buttons["town.cell.8"])
        wait(for:[merged],timeout:5)
        app.buttons["town.guide"].tap()
        XCTAssertTrue(app.staticTexts["三个相邻，长成一座城"].waitForExistence(timeout:5))
        app.buttons["完成"].tap()
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.buttons["town.cell.0"].isHittable)
    }

    private func townFixture() throws -> String {
        var board:[Any]=Array(repeating:NSNull(),count:36)
        for (index,kind) in [(1,"grass"),(7,"grass"),(15,"tree"),(18,"hut"),(24,"bear"),(27,"rock"),(31,"bush")] {
            board[index] = ["kind":kind,"id":index,"superObject":false]
        }
        let position:[String:Any] = ["board":board,"current":"grass","reserve":[],"random":["state":42],"serial":35,
            "score":0,"coins":3000,"turns":0,"stock":["grass":7,"bush":7,"tree":7,"crystal":4,"bot":4],"finished":false,"message":"三个草地，合成一片灌木。"]
        return String(decoding:try JSONSerialization.data(withJSONObject:["position":position,"history":[]]),as:UTF8.self)
    }

    @MainActor
    func testTempleRunMovesPausesAndRestores() throws {
        let app=launchApp(runnerFixture:try runnerFixture())
        openGame(app,identifier:"game.runner")
        XCTAssertTrue(app.buttons["runner.start"].waitForExistence(timeout:10));app.buttons["runner.start"].tap()
        let distance=app.staticTexts["runner.distance"],before=distance.label
        let moving=expectation(for:NSPredicate(format:"label != %@",before),evaluatedWith:distance)
        wait(for:[moving],timeout:5)
        app.buttons["runner.pause"].tap();let paused=distance.label
        XCTAssertTrue(app.buttons["runner.start"].waitForExistence(timeout:5))
        attach(app,name:"Temple Run paused 3D temple")
        XCTAssertEqual(distance.label,paused)
        app.terminate();app.launchEnvironment.removeValue(forKey:"OFFLINE_GAMES_UI_TEST_RUNNER_STATE");app.launch();openGame(app,identifier:"game.runner")
        XCTAssertTrue(app.buttons["runner.start"].waitForExistence(timeout:10));XCTAssertEqual(app.staticTexts["runner.distance"].label,paused)
    }

    @MainActor
    func testTempleRunControlsTurnAndLandscape() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        let app=launchApp(runnerFixture:try runnerFixture(phase:"running",distance:24),runnerFreeze:true)
        openGame(app,identifier:"game.runner")
        let scene=app.descendants(matching:.any)["runner.scene"]
        XCTAssertTrue(app.buttons["runner.jump"].waitForExistence(timeout:10))
        app.buttons["runner.jump"].tap();XCTAssertTrue((scene.value as? String)?.contains("跳跃") == true)
        app.buttons["runner.slide"].tap();XCTAssertTrue((scene.value as? String)?.contains("滑行") == true)
        app.buttons["runner.right"].tap();XCTAssertTrue((scene.value as? String)?.contains("向右") == true)
        XCUIDevice.shared.orientation = .landscapeLeft
        let window=app.windows.firstMatch
        let rotated=expectation(for:NSPredicate { _,_ in let frame=window.frame;return frame.width>frame.height },evaluatedWith:window)
        wait(for:[rotated],timeout:15)
        XCTAssertTrue(app.buttons["runner.jump"].isHittable);XCTAssertTrue(app.buttons["runner.pause"].isHittable)
        attach(app,name:"Temple Run Landscape 3D jungle")
        app.terminate()
        let corner=launchApp(runnerFixture:try runnerFixture(phase:"running",distance:159),runnerFreeze:true)
        openGame(corner,identifier:"game.runner")
        corner.buttons["runner.left"].tap()
        XCTAssertTrue(corner.staticTexts["runner.result"].waitForExistence(timeout:5))
        XCTAssertTrue(corner.staticTexts["runner.result"].label.contains("转错"))
    }

    @MainActor
    func testTempleRunClassicGesturesWithoutButtons() throws {
        let app=launchApp(runnerFixture:try runnerFixture(phase:"running",distance:24),runnerFreeze:true,runnerButtons:false)
        openGame(app,identifier:"game.runner")
        let scene=app.descendants(matching:.any)["runner.scene"]
        XCTAssertTrue(scene.waitForExistence(timeout:10));XCTAssertFalse(app.buttons["runner.jump"].exists)
        attach(app,name:"Temple Run original-style portrait")
        scene.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.7)).press(forDuration:0.05,thenDragTo:scene.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.4)))
        XCTAssertTrue((scene.value as? String)?.contains("跳跃") == true)
        scene.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.4)).press(forDuration:0.05,thenDragTo:scene.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.7)))
        XCTAssertTrue((scene.value as? String)?.contains("滑行") == true)
    }

    @MainActor
    func testTempleRunLiveSwipesTraverseLeftAndRightCorners() throws {
        for firstTurn in [1,-1] {
            let app=launchApp(runnerFixture:try runnerCornerFixture(firstTurn:firstTurn),runnerButtons:false)
            openGame(app,identifier:"game.runner")
            let scene=app.descendants(matching:.any)["runner.scene"]
            XCTAssertTrue(app.buttons["runner.start"].waitForExistence(timeout:10))
            app.buttons["runner.start"].tap()
            func swipe(_ turn:Int) {
                if turn>0 { scene.swipeRight(velocity:.fast) } else { scene.swipeLeft(velocity:.fast) }
            }
            swipe(firstTurn)
            let first=expectation(for:NSPredicate { _,_ in (scene.value as? String)?.contains("已通过 1 个路口") == true },evaluatedWith:scene)
            wait(for:[first],timeout:4)
            XCTAssertFalse(app.staticTexts["runner.result"].exists)
            // XCTest snapshots can take longer than the turn window. Schedule
            // the second swipe using the live distance, without freezing the run.
            let label=app.staticTexts["runner.distance"].label
            let distance=Double(label.components(separatedBy:" 米")[0]) ?? 80
            let delay=max(0,(111-distance)/13.1-0.25)
            Thread.sleep(forTimeInterval:delay)
            swipe(-firstTurn)
            let second=expectation(for:NSPredicate { _,_ in (scene.value as? String)?.contains("已通过 2 个路口") == true },evaluatedWith:scene)
            wait(for:[second],timeout:4)
            XCTAssertFalse(app.staticTexts["runner.result"].exists)
            XCTAssertTrue((scene.value as? String)?.contains(firstTurn>0 ? "已左转" : "已右转") == true)
            app.buttons["runner.pause"].tap()
            attach(app,name:firstTurn>0 ? "Temple Run live right then left swipe" : "Temple Run live left then right swipe")
            app.terminate()
        }
    }

    @MainActor
    func testTempleRunOriginalObstacleAndPickupArtwork() throws {
        for (index,kind) in ["magnet","shield","boost","megaCoin"].enumerated() {
            var state=try JSONSerialization.jsonObject(with:Data(runnerFixture(phase:"running",distance:24).utf8)) as! [String:Any]
            let hazardKinds=["largeRoot","gate","fire","brokenPath"]
            state["hazards"]=[["id":9,"kind":hazardKinds[index],"distance":42,"lane":1]]
            state["coins"]=(0..<15).map { ["id":100+$0,"distance":27+Double($0)*0.65,"lane":-1,"height":0.5] as [String:Any] }
            state["pickups"]=[["id":10,"distance":35,"kind":kind,"height":2.5]]
            let fixture=String(decoding:try JSONSerialization.data(withJSONObject:state),as:UTF8.self)
            let app=launchApp(runnerFixture:fixture,runnerFreeze:true,runnerButtons:false)
            openGame(app,identifier:"game.runner")
            XCTAssertTrue(app.descendants(matching:.any)["runner.scene"].waitForExistence(timeout:10))
            attach(app,name:"Temple Run original art \(kind)")
            app.terminate()
        }
    }

    private func runnerCornerFixture(firstTurn:Int) throws -> String {
        var state=try JSONSerialization.jsonObject(with:Data(runnerFixture(phase:"paused",distance:64).utf8)) as! [String:Any]
        let heading=Double(firstTurn) * .pi/2
        state["segments"]=[
            ["id":1,"start":["x":0,"z":0],"distance":0,"length":80,"heading":0,"turn":firstTurn,"junction":false],
            ["id":2,"start":["x":0,"z":-80],"distance":80,"length":40,"heading":heading,"turn":-firstTurn,"junction":false],
            ["id":3,"start":["x":40*firstTurn,"z":-80],"distance":120,"length":160,"heading":0,"turn":1,"junction":false]
        ] as [[String:Any]]
        state["turnsMade"]=0
        return String(decoding:try JSONSerialization.data(withJSONObject:state),as:UTF8.self)
    }

    private func runnerFixture(phase:String="paused",distance:Double=0) throws -> String {
        let state:[String:Any] = ["phase":phase,"session":UUID().uuidString,"random":["seed":7],
            "segments":[["id":1,"start":["x":0,"z":0],"distance":0,"length":160,"heading":0,"turn":1]],
            "hazards":phase == "running" ? [["id":9,"kind":"largeRoot","distance":55,"lane":0]] : [],"coins":phase == "running" ? [["id":2,"distance":26,"lane":0,"height":1],["id":3,"distance":30,"lane":0,"height":1],["id":4,"distance":34,"lane":0,"height":1]] : [],"pickups":phase == "running" ? [["id":10,"distance":42,"kind":"magnet"]] : [],"processed":[],"serial":10,"distance":distance,"lateral":0,"targetLateral":0,
            "action":"run","actionTime":0,"chaseTime":0,"slowTime":0,"powerTime":0,"wingTime":0,"cameraHeading":0,
            "collected":0,"coinsEarned":0,"bonusMeter":0,"bonusFills":0,"bonusScore":0,"trips":0,"jumps":0,"slides":0,
            "revives":0,"powerCounts":[:],"banked":false,"message":"逃离神庙","deathReason":""]
        return String(decoding:try JSONSerialization.data(withJSONObject:state),as:UTF8.self)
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
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    @MainActor private func launchApp(militaryFixture: String? = nil, spiderFixture: String? = nil, doudizhuFixture: String? = nil, effectPreview: Bool = false, klondikeFixture: String? = nil, militaryFreezeAI: Bool = false, tetrisFixture: String? = nil, townFixture: String? = nil, runnerFixture: String? = nil, runnerFreeze: Bool = false, runnerButtons: Bool = true, towerFixture:String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_STORAGE"] = "OfflineGamesUITests.\(UUID().uuidString)"
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_MILITARY_STATE"] = militaryFixture
        if militaryFreezeAI { app.launchEnvironment["OFFLINE_GAMES_UI_TEST_MILITARY_FREEZE_AI"] = "1" }
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_RUNNER_STATE"] = runnerFixture
        if runnerFreeze { app.launchEnvironment["OFFLINE_GAMES_UI_TEST_RUNNER_FREEZE"] = "1"; if runnerButtons { app.launchEnvironment["OFFLINE_GAMES_UI_TEST_RUNNER_BUTTONS"] = "1" } }
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_TOWER_STATE"] = towerFixture
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_TOWN_STATE"] = townFixture
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_TETRIS_STATE"] = tetrisFixture
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_SPIDER_STATE"] = spiderFixture
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_DOUDIZHU_STATE"] = doudizhuFixture
        app.launchEnvironment["OFFLINE_GAMES_UI_TEST_KLONDIKE_STATE"] = klondikeFixture
        if effectPreview { app.launchEnvironment["OFFLINE_GAMES_UI_TEST_EFFECT_PREVIEW"] = "1" }
        app.launch()
        return app
    }
}

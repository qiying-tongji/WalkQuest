import XCTest

final class FoundationUITests: XCTestCase {
    @MainActor
    func testFoundationLaunchAndNavigation() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["diagnostics"].tap()
        XCTAssertTrue(app.staticTexts["sharedValue"].waitForExistence(timeout: 20))
        app.buttons["incrementValue"].tap()
        XCTAssertEqual(app.staticTexts["sharedValue"].label, "共享测试值：1")
        #if os(visionOS)
        XCTAssertTrue(app.staticTexts["practiceStatus"].exists)
        #else
        app.buttons["完成"].tap()
        app.tabBars.buttons["冒险"].tap()
        XCTAssertTrue(app.staticTexts["沿着微光，慢慢走"].exists)
        app.tabBars.buttons["足迹"].tap()
        XCTAssertTrue(app.navigationBars["足迹"].exists)
        app.tabBars.buttons["岛屿"].tap()
        app.buttons["diagnostics"].tap()
        XCTAssertEqual(app.staticTexts["sharedValue"].label, "共享测试值：1")
        #endif
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Stage0-running"
        shot.lifetime = .keepAlways
        add(shot)
    }
    @MainActor
    func testStage2RealTimingRecoveryAndConfirmation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing","--reset-test-session"]
        app.launch()
        func tap(_ id:String) {
            let b=app.buttons[id]
            for _ in 0..<6 {
                if b.isHittable { break }
                #if os(visionOS)
                if app.scrollViews["practicePanel"].exists { app.scrollViews["practicePanel"].swipeUp() } else { app.scrollViews["prototypeScroll"].swipeUp() }
                #else
                app.scrollViews["prototypeScroll"].swipeUp()
                #endif
            }
            XCTAssertTrue(b.waitForExistence(timeout:5));b.tap()
        }
        func waitLabel(_ id:String, _ label:String, timeout:Double=10) {
            let predicate=NSPredicate(format:"label == %@",label)
            let expect=XCTNSPredicateExpectation(predicate:predicate,object:app.staticTexts[id])
            XCTAssertEqual(XCTWaiter.wait(for:[expect],timeout:timeout),.completed)
        }
        app.buttons["startAdventure"].tap()
        tap("viewTutorial")
        XCTAssertTrue(app.staticTexts["24秒"].exists)
        tap("enterPractice")
        waitLabel("activeSeconds","有效活动 2 秒",timeout:10)
        tap("pauseResume")
        let remaining=app.staticTexts["remainingTime"].label
        app.terminate()
        app.launchArguments=["--ui-testing"]
        app.launch()
        app.buttons["startAdventure"].tap()
        waitLabel("sessionStatus","已暂停 · 点击继续")
        XCTAssertEqual(app.staticTexts["remainingTime"].label,remaining)
        tap("pauseResume")
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:40))
        XCTAssertTrue(app.staticTexts["已达目标，尚未结算 · 待本人确认"].exists)
        app.terminate()
        app.launch()
        app.buttons["startAdventure"].tap()
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:10))
        tap("confirmPrototype")
        XCTAssertTrue(app.staticTexts["已到账 30微光 · 1枚碎片"].waitForExistence(timeout:10))
        tap("returnIsland")
        app.terminate();app.launch()
        app.buttons["reviewLatest"].tap()
        XCTAssertTrue(app.staticTexts["已到账 30微光 · 1枚碎片"].waitForExistence(timeout:10))
    }
    #if os(iOS)
    @MainActor
    func testStage2BackgroundPauses() throws {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--reset-test-session"]
        app.launch(); app.buttons["startAdventure"].tap()
        let scroll=app.scrollViews["prototypeScroll"]
        for _ in 0..<6 { if app.buttons["viewTutorial"].isHittable { break };scroll.swipeUp() }
        app.buttons["viewTutorial"].tap();app.buttons["enterPractice"].tap()
        let active=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label == %@","有效活动 2 秒"),object:app.staticTexts["activeSeconds"])
        XCTAssertEqual(XCTWaiter.wait(for:[active],timeout:12),.completed)
        let before=app.staticTexts["activeSeconds"].label
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval:4)
        app.activate()
        XCTAssertEqual(app.staticTexts["sessionStatus"].label,"已暂停 · 点击继续")
        let after=app.staticTexts["activeSeconds"].label
        func seconds(_ text:String)->Int { Int(text.components(separatedBy:CharacterSet.decimalDigits.inverted).joined()) ?? -100 }
        XCTAssertLessThanOrEqual(seconds(after)-seconds(before),2)
        let stable=app.staticTexts["remainingTime"].label
        Thread.sleep(forTimeInterval:2)
        XCTAssertEqual(app.staticTexts["remainingTime"].label,stable)
    }
    #endif


    @MainActor
    func testActivityTimeAndInlineActions() throws {
        for variant in 0..<5 {
            let app=XCUIApplication()
            app.launchArguments=["--ui-testing","--reset-test-session"]
            if variant == 3 { app.launchArguments += ["-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryXXXL"] }
            app.launch();app.buttons["startAdventure"].tap()
            func reveal(_ element:XCUIElement) {
                for _ in 0..<9 { if element.isHittable { break }; app.scrollViews["prototypeScroll"].swipeUp() }
                XCTAssertTrue(element.isHittable)
            }
            let selected=variant < 3 ? variant : 2
            let choice=app.buttons["activityChoice\(selected)"]
            reveal(choice);choice.tap()
            if variant == 4 {
                let free=app.buttons["自由计时"];reveal(free);free.tap()
                XCTAssertTrue(app.steppers["customMinutes"].exists)
                app.steppers["customMinutes"].buttons.element(boundBy:1).tap()
            }
            let next=app.buttons["viewTutorial"];reveal(next)
            XCTAssertTrue(app.staticTexts["estimatedReward"].isHittable)
            XCTAssertGreaterThan(next.frame.minY,app.staticTexts["estimatedReward"].frame.maxY)
            XCTAssertTrue(app.staticTexts["selectedActivitySummary"].label.contains(["散步","原地踏步","舒展抬臂"][selected]))
            let shot=XCTAttachment(screenshot:XCUIScreen.main.screenshot())
            shot.name="Activity-time-\(variant)";shot.lifetime = .keepAlways;add(shot)
            next.tap()
            XCTAssertFalse(app.staticTexts["抬起2秒 · 短停1秒 · 放下2秒 · 自然停顿1秒"].exists)
            let start=app.buttons["enterPractice"];reveal(start)
            XCTAssertTrue(start.isHittable)
            app.terminate()
        }
    }
    @MainActor
    func testChapterOneFiveEventsAndExports() throws {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--reset-test-session"]
        app.launch();app.buttons["startAdventure"].tap()
        func reveal(_ element:XCUIElement) {
            for _ in 0..<9 {
                if element.isHittable { break }
                #if os(visionOS)
                if app.scrollViews["practicePanel"].exists { app.scrollViews["practicePanel"].swipeUp() } else { app.scrollViews["prototypeScroll"].swipeUp() }
                #else
                app.scrollViews["prototypeScroll"].swipeUp()
                #endif
            }
            XCTAssertTrue(element.isHittable)
        }
        for index in 0..<5 {
            let next=app.buttons["viewTutorial"];reveal(next);next.tap()
            let start=app.buttons["enterPractice"];reveal(start);start.tap()
            XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:40))
            reveal(app.buttons["confirmPrototype"]);app.buttons["confirmPrototype"].tap()
            let amount=index < 3 ? 30 : 0
            XCTAssertTrue(app.staticTexts["已到账 \(amount)微光 · 1枚碎片"].waitForExistence(timeout:8))
            if index < 4 {
                #if os(visionOS)
                app.buttons["closePractice"].tap();app.buttons["startAdventure"].tap()
                #else
                let advance=app.buttons["nextEvent"];reveal(advance);advance.tap()
                #endif
            }
        }
        let collection=app.staticTexts["chapterComplete"];reveal(collection)
        XCTAssertTrue(collection.exists)
        let export=app.buttons["openCardExport"];reveal(export);export.tap()
        let generate=app.buttons["exportPNG"]
        for _ in 0..<5 { if generate.isHittable { break }; app.scrollViews.firstMatch.swipeUp() }
        generate.tap()
        let success=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS %@","1080 × 1440"),object:app.staticTexts["exportStatus"])
        XCTAssertEqual(XCTWaiter.wait(for:[success],timeout:15),.completed)
        app.buttons["完成"].tap()
        let wallpaper=app.buttons["openWallpaper"];reveal(wallpaper);wallpaper.tap()
        let wall=app.buttons["exportPNG"]
        for _ in 0..<5 { if wall.isHittable { break };app.scrollViews.firstMatch.swipeUp() }
        wall.tap()
        let wallSuccess=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS %@","1170 × 2532"),object:app.staticTexts["exportStatus"])
        XCTAssertEqual(XCTWaiter.wait(for:[wallSuccess],timeout:15),.completed)
        app.terminate();app.launchArguments=["--ui-testing"];app.launch()
        XCTAssertTrue(app.staticTexts["主线 5/30 · 修复 1/6 · 90微光"].waitForExistence(timeout:8))
    }

    @MainActor
    func testStage4ResourceDownloadCancelAndFallback() throws {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--reset-test-resources"]
        app.launch();app.buttons["openResources"].tap()
        app.buttons["downloadResource"].tap()
        func status(_ text:String,timeout:Double=40) {
            let e=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS %@",text),object:app.staticTexts["resourceStatus"])
            XCTAssertEqual(XCTWaiter.wait(for:[e],timeout:timeout),.completed)
        }
        status("下载成功")
        let details=app.buttons["下载来源与检查记录"]
        for _ in 0..<5 { if details.isHittable { break };app.scrollViews.firstMatch.swipeUp() }
        details.tap()
        let field=app.textFields["resourceURL"].exists ? app.textFields["resourceURL"] : app.textViews["resourceURL"]
        func setURL(_ value:String) {
            for _ in 0..<6 { if field.isHittable { break };app.scrollViews.firstMatch.swipeUp() }
            let clear=app.buttons["clearSource"]
            for _ in 0..<3 { if clear.isHittable { break };app.scrollViews.firstMatch.swipeUp() }
            clear.tap();field.tap();field.typeText(value)
            app.buttons["applySource"].tap()
            XCTAssertEqual(field.value as? String,value)
        }
        setURL("https://127.0.0.1:9/unreachable.json")
        for _ in 0..<6 { if app.buttons["downloadResource"].isHittable { break };app.scrollViews.firstMatch.swipeDown() }
        app.buttons["downloadResource"].tap();status("保留已校验缓存")
        setURL("https://httpbingo.org/delay/5")
        for _ in 0..<6 { if app.buttons["downloadResource"].isHittable { break };app.scrollViews.firstMatch.swipeDown() }
        app.buttons["downloadResource"].tap()
        XCTAssertTrue(app.buttons["cancelResource"].waitForExistence(timeout:4))
        app.buttons["cancelResource"].tap();status("已取消",timeout:12)
        app.terminate();app.launchArguments=["--ui-testing"];app.launch()
        app.buttons["openResources"].tap();status("使用已校验缓存",timeout:10)
    }

    #if os(visionOS)
    @MainActor
    func testStage4RealWindowsCloseResumeAndRewardSync() throws {
        let app=XCUIApplication();app.launchArguments=["--ui-testing","--reset-test-session"]
        app.launch();app.buttons["startAdventure"].tap()
        let next=app.buttons["viewTutorial"]
        for _ in 0..<7 { if next.isHittable { break };app.scrollViews["prototypeScroll"].swipeUp() }
        next.tap()
        let start=app.buttons["enterPractice"]
        for _ in 0..<5 { if start.isHittable { break };app.scrollViews["prototypeScroll"].swipeUp() }
        start.tap()
        XCTAssertTrue(app.scrollViews["practicePanel"].waitForExistence(timeout:12))
        let active=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label == %@","有效活动 2 秒"),object:app.staticTexts["activeSeconds"])
        XCTAssertEqual(XCTWaiter.wait(for:[active],timeout:12),.completed)
        app.buttons["pauseResume"].tap()
        let remaining=app.staticTexts["remainingTime"].label
        app.buttons["closePractice"].tap()
        app.buttons["startAdventure"].tap()
        XCTAssertTrue(app.scrollViews["practicePanel"].waitForExistence(timeout:10))
        XCTAssertEqual(app.staticTexts["sessionStatus"].label,"已暂停 · 点击继续")
        XCTAssertEqual(app.staticTexts["remainingTime"].label,remaining)
        app.buttons["startAdventure"].tap()
        XCTAssertEqual(app.scrollViews.matching(identifier:"practicePanel").count,1)
        app.buttons["pauseResume"].tap()
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:40))
        app.buttons["confirmPrototype"].tap()
        XCTAssertTrue(app.staticTexts["主线 1/30 · 修复 0/6 · 30微光"].waitForExistence(timeout:8))
        app.buttons["closePractice"].tap()
    }
    #endif

    @MainActor
    func testStage4ActivitiesHaveNoGuidance() throws {
        let app=XCUIApplication();app.launchArguments=["--ui-testing","--reset-test-session"]
        app.launch();app.buttons["startAdventure"].tap()
        let eye=app.buttons["activityChoice4"]
        for _ in 0..<7 { if eye.isHittable { break };app.scrollViews["prototypeScroll"].swipeUp() }
        eye.tap()
        let next=app.buttons["viewTutorial"]
        for _ in 0..<7 { if next.isHittable { break };app.scrollViews["prototypeScroll"].swipeUp() }
        XCTAssertTrue(app.staticTexts["selectedActivitySummary"].label.contains("闭目休息"))
        #if os(iOS)
        let shot=XCTAttachment(screenshot:XCUIScreen.main.screenshot());shot.name="Stage4-activities";shot.lifetime = .keepAlways;add(shot)
        #endif
        next.tap()
        XCTAssertTrue(app.staticTexts["先坐稳再闭目，随时可以睁眼。"].exists)
        XCTAssertFalse(app.staticTexts["抬起2秒 · 短停1秒 · 放下2秒 · 自然停顿1秒"].exists)
    }

    #if os(visionOS)
    @MainActor
    func testStage4WindowVisualReview() throws {
        let app=XCUIApplication();app.launchArguments=["--ui-testing","--reset-test-session"]
        app.launch();app.buttons["startAdventure"].tap()
        let next=app.buttons["viewTutorial"]
        for _ in 0..<7 { if next.isHittable { break };app.scrollViews["prototypeScroll"].swipeUp() }
        next.tap()
        let start=app.buttons["enterPractice"]
        for _ in 0..<5 { if start.isHittable { break };app.scrollViews["prototypeScroll"].swipeUp() }
        start.tap()
        XCTAssertTrue(app.scrollViews["practicePanel"].waitForExistence(timeout:10))
        app.buttons["pauseResume"].tap()
        XCTAssertEqual(app.staticTexts["sessionStatus"].label,"已暂停 · 点击继续")
        FileHandle.standardError.write(Data("STAGE4_WINDOWS_READY\n".utf8))
        Thread.sleep(forTimeInterval:15)
        app.buttons["closePractice"].tap()
    }
    #endif

    @MainActor
    func testStage5AllThirtyEventsAndCollections() throws {
        let app=XCUIApplication();app.launchArguments=["--ui-testing","--reset-test-session"]
        app.launch()
        func reveal(_ element:XCUIElement,limit:Int=12) {
            for _ in 0..<limit {
                if element.isHittable { break }
                #if os(visionOS)
                if app.scrollViews["practicePanel"].exists { app.scrollViews["practicePanel"].swipeUp() }
                else if app.scrollViews["prototypeScroll"].exists { app.scrollViews["prototypeScroll"].swipeUp() }
                else { app.scrollViews.firstMatch.swipeUp() }
                #else
                if app.scrollViews["prototypeScroll"].exists { app.scrollViews["prototypeScroll"].swipeUp() }
                else { app.scrollViews.firstMatch.swipeUp() }
                #endif
            }
            XCTAssertTrue(element.isHittable)
        }
        let begin=app.buttons["startAdventure"];reveal(begin);begin.tap()
        for i in 0..<30 {
            FileHandle.standardError.write(Data("STAGE5_EVENT_\(i+1)_START\n".utf8))
            let next=app.buttons["viewTutorial"];reveal(next);next.tap()
            let start=app.buttons["enterPractice"];reveal(start);start.tap()
            XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:40))
            reveal(app.buttons["confirmPrototype"]);app.buttons["confirmPrototype"].tap()
            let amount=i<3 ? 30 : 0
            XCTAssertTrue(app.staticTexts["已到账 \(amount)微光 · 1枚碎片"].waitForExistence(timeout:10))
            FileHandle.standardError.write(Data("STAGE5_EVENT_\(i+1)_CONFIRMED\n".utf8))
            if i%5==4 {
                let complete=app.staticTexts["chapterComplete"];reveal(complete);XCTAssertTrue(complete.exists)
                let card=app.buttons["openCardExport"];reveal(card);card.tap()
                let generate=app.buttons["exportPNG"]
                for _ in 0..<6 { if generate.isHittable { break };app.scrollViews.firstMatch.swipeUp() }
                generate.tap()
                let check=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS %@","1080 × 1440"),object:app.staticTexts["exportStatus"])
                XCTAssertEqual(XCTWaiter.wait(for:[check],timeout:15),.completed)
                app.buttons["完成"].tap()
                let wall=app.buttons["openWallpaper"];reveal(wall);wall.tap()
                let make=app.buttons["exportPNG"]
                for _ in 0..<6 { if make.isHittable { break };app.scrollViews.firstMatch.swipeUp() }
                make.tap()
                let wallpaper=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS %@","1170 × 2532"),object:app.staticTexts["exportStatus"])
                XCTAssertEqual(XCTWaiter.wait(for:[wallpaper],timeout:15),.completed)
                app.buttons["完成"].tap()
            }
            if i<29 {
                #if os(visionOS)
                app.buttons["closePractice"].tap()
                let home=app.buttons["startAdventure"];reveal(home);home.tap()
                #else
                let advance=app.buttons["nextEvent"];reveal(advance);advance.tap()
                #endif
            }
        }
        let ending=app.staticTexts["storyComplete"];reveal(ending);XCTAssertTrue(ending.exists)
        app.terminate();app.launchArguments=["--ui-testing"];app.launch()
        let progress=app.staticTexts["worldProgress"];reveal(progress)
        XCTAssertEqual(progress.label,"主线 30/30 · 修复 6/6 · 90微光")
        let review=app.buttons["reviewLatest"];reveal(review);review.tap()
        XCTAssertTrue(app.staticTexts["已到账 0微光 · 1枚碎片"].waitForExistence(timeout:10))
    }

    // Run after the all-thirty-events test; deliberately reopens its saved archive.
    func testStage5SavedArchiveReview() throws {
        let app=XCUIApplication();app.launchArguments=["--ui-testing"];app.launch()
        func reveal(_ element:XCUIElement) {
            for _ in 0..<28 {
                if element.isHittable { break }
                app.scrollViews.firstMatch.swipeUp()
            }
            XCTAssertTrue(element.isHittable)
        }
        let progress=app.staticTexts["worldProgress"];reveal(progress)
        XCTAssertEqual(progress.label,"主线 30/30 · 修复 6/6 · 90微光","Run testStage5AllThirtyEventsAndCollections first")
        let begin=app.buttons["startAdventure"];reveal(begin);begin.tap()
        XCTAssertTrue(app.staticTexts["第6章 · 微光不散场 · 自动保存"].waitForExistence(timeout:5))
        app.buttons["返回"].tap()
        #if os(visionOS)
        app.buttons["足迹"].firstMatch.tap()
        #else
        app.tabBars.buttons["足迹"].tap()
        #endif
        func exportPNG(_ dimensions:String) {
            let make=app.buttons["exportPNG"];reveal(make);make.tap()
            let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS %@",dimensions),object:app.staticTexts["exportStatus"])
            XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:15),.completed)
            app.buttons["closePNGExport"].tap()
        }
        for place in ["灯塔","车站","温室","邮局","观景台","海湾广场"] {
            let wall=app.buttons["预览与导出\(place)壁纸"];reveal(wall);wall.tap()
            exportPNG("1170 × 2532")
        }
        let photo=app.staticTexts["旧岛往事 · 树洞里的合照"];reveal(photo)
        XCTAssertTrue(photo.exists)
        let letter=app.staticTexts["留给未来的你 · 没有日期的信"];reveal(letter)
        XCTAssertTrue(letter.exists)
        let attachment=XCTAttachment(screenshot:app.screenshot());attachment.name="Stage5-saved-memories";attachment.lifetime = .keepAlways;add(attachment)
        for chapter in stride(from:6,through:1,by:-1) {
            let receipt=app.buttons[String(format:"receipt-C%02dE05",chapter)];reveal(receipt);receipt.tap()
            let card=app.buttons["openCardExport"];reveal(card);card.tap()
            exportPNG("1080 × 1440")
            app.buttons["closeStoryReview"].tap()
        }
    }

    // Regression fixture: actual full-run archive with only C06E05 reset to preview.
    func testStage5TerminalWindowRegression() throws {
        let app=XCUIApplication();app.launchArguments=["--ui-testing"];app.launch()
        func reveal(_ element:XCUIElement) {
            for _ in 0..<18 {
                if element.isHittable { break }
                let panel=app.scrollViews["practicePanel"].exists ? app.scrollViews["practicePanel"] : app.scrollViews.firstMatch
                panel.swipeUp()
            }
            XCTAssertTrue(element.isHittable)
        }
        let progress=app.staticTexts["worldProgress"];reveal(progress)
        guard progress.label == "主线 29/30 · 修复 5/6 · 90微光" else {
            throw XCTSkip("此回归需先准备独立的29事件测试存档；正常整套验证已由30事件用例覆盖。")
        }
        XCTAssertEqual(progress.label,"主线 29/30 · 修复 5/6 · 90微光")
        let begin=app.buttons["startAdventure"];reveal(begin);begin.tap()
        let next=app.buttons["viewTutorial"];reveal(next);next.tap()
        let start=app.buttons["enterPractice"];reveal(start);start.tap()
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:40));app.buttons["confirmPrototype"].tap()
        let complete=app.staticTexts["chapterComplete"];reveal(complete)
        let card=app.buttons["openCardExport"];reveal(card);card.tap()
        let make=app.buttons["exportPNG"]
        for _ in 0..<8 { if make.isHittable { break };app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(make.isHittable);make.tap()
        let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS %@","1080 × 1440"),object:app.staticTexts["exportStatus"])
        XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:15),.completed)
        app.buttons["closePNGExport"].tap()
        let ending=app.staticTexts["storyComplete"];reveal(ending)
        #if os(visionOS)
        app.buttons["closePractice"].tap()
        #endif
        app.terminate();app.launchArguments=["--ui-testing"];app.launch()
        let restored=app.staticTexts["worldProgress"];reveal(restored)
        XCTAssertEqual(restored.label,"主线 30/30 · 修复 6/6 · 90微光")
    }

}

extension FoundationUITests {
    @MainActor func testStageSevenRecovery() throws {
        continueAfterFailure=false
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--stage6-ui-testing","--stage6-empty","--reset-test-session"]
        app.launch()
        func tap(_ id:String) {
            let b=app.buttons[id].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout:12),id);b.tap()
        }
        tap("homeMovement");tap("startPlan");tap("enterPractice")
        let status=app.staticTexts["sessionStatus"].firstMatch
        XCTAssertTrue(status.waitForExistence(timeout:14))
        Thread.sleep(forTimeInterval:4)
        tap("pauseResume")
        let seconds=app.staticTexts["remainingTime"].firstMatch.label
        XCTAssertEqual(status.label,"已暂停 · 点击继续")
        #if os(visionOS)
        tap("closePractice")
        #else
        app.terminate();app.launchArguments.removeLast();app.launch();tap("homeMovement")
        #endif
        tap("resumeWorkout")
        XCTAssertTrue(status.waitForExistence(timeout:12))
        XCTAssertEqual(status.label,"已暂停 · 点击继续")
        XCTAssertEqual(app.staticTexts["remainingTime"].firstMatch.label,seconds)
        tap("pauseResume")
        Thread.sleep(forTimeInterval:5)
        XCTAssertNotEqual(app.staticTexts["remainingTime"].firstMatch.label,seconds)
        #if os(visionOS)
        tap("closePractice")
        #else
        tap("暂停并退出")
        #endif
    }
}
#if os(iOS)
extension FoundationUITests {
    @MainActor func testStageSevenMusic() throws {
        continueAfterFailure=false
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--stage6-ui-testing","--stage6-partial","--reset-test-session"]
        app.launch()
        for id in ["homeMovement","startPlan","enterPractice"] {
            let b=app.buttons[id].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout:7));b.tap()
        }
        let status=app.staticTexts["sessionStatus"].firstMatch
        XCTAssertTrue(status.waitForExistence(timeout:10))
        Thread.sleep(forTimeInterval:4)
        let song=app.staticTexts["trackName"].firstMatch
        let songs=Set(["沿海小路","月台晚风","灯塔晨笺"])
        let first=song.label
        XCTAssertTrue(songs.contains(first))
        let change=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label != %@",first),object:song)
        XCTAssertEqual(XCTWaiter.wait(for:[change],timeout:58),.completed)
        XCTAssertTrue(songs.contains(song.label))
        XCTAssertEqual(status.label,"正在计时")
        XCTAssertFalse(app.staticTexts["音乐暂时无法播放，计时仍在继续。"].exists)
        let second=song.label
        app.buttons["nextTrack"].tap()
        XCTAssertTrue(songs.contains(song.label))
        XCTAssertNotEqual(song.label,second)
        app.buttons["pauseResume"].tap()
        XCTAssertEqual(status.label,"已暂停 · 点击继续")
    }
}
#endif

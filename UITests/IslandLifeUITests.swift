import XCTest

@MainActor final class IslandLifeUITests:XCTestCase {
    override func setUpWithError() throws { continueAfterFailure=false }
    private func reveal(_ element:XCUIElement,in app:XCUIApplication,limit:Int=24) {
        for attempt in 0..<limit {
            let ids=["pngExportScroll","memoryBookScroll","workshopScroll","gardenScroll","settingsForm","weeklyLifeScroll","storyReviewScroll","practicePanel","prototypeScroll","footprintsScroll","homeScroll"]
            var scroll=app.scrollViews.firstMatch
            for id in ids {
                let candidate=app.descendants(matching:.any).matching(identifier:id).firstMatch
                if candidate.exists { scroll=candidate;break }
            }
            let frame=element.exists ? element.frame : .zero
            let bounds=CGRect(x:scroll.frame.minX+4,y:scroll.frame.minY+65,width:scroll.frame.width-8,height:scroll.frame.height-90)
            let point=CGPoint(x:frame.midX,y:frame.midY)
            if element.isHittable && bounds.contains(point) && frame.intersection(bounds).height>=min(40,frame.height)*0.85 { return }
            let down = !frame.isEmpty ? frame.midY<scroll.frame.midY : (attempt>=8 && attempt<16)
            if down { scroll.swipeDown(velocity:.slow) } else { scroll.swipeUp(velocity:.slow) }
        }
        XCTFail("Could not fully reveal \(element.identifier)")
    }
    private func selectDecoration(_ id:String,in app:XCUIApplication) {
        let cell=app.descendants(matching:.any).matching(identifier:"decor-\(id)").firstMatch
        reveal(cell,in:app)
        #if os(visionOS)
        cell.tap()
        #else
        cell.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5)).tap()
        #endif
    }
    private func enableReducedMotion(_ app:XCUIApplication) {
        let toggle=app.buttons["reduceIslandMotion"].firstMatch;reveal(toggle,in:app)
        if !toggle.label.contains("已开启") { toggle.tap() }
        XCTAssertTrue(toggle.label.contains("已开启"))
    }
    private func go(_ name:String,_ app:XCUIApplication) {
        #if os(visionOS)
        app.buttons[name].firstMatch.tap()
        #else
        app.tabBars.buttons[name].tap()
        #endif
    }
    private func book(_ app:XCUIApplication,count:Int,cancelSave:Bool=false) {
        go("足迹",app)
        let open=app.buttons["openMemoryBook"];reveal(open,in:app);open.tap()
        let generate=app.buttons["generateMemoryPDF"];reveal(generate,in:app);generate.tap()
        let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label == %@","PDF已生成 · 8页 · 主线\(count)/30"),object:app.staticTexts["memoryPDFStatus"])
        XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:40),.completed)
        let save=app.buttons["saveMemoryPDF"];XCTAssertTrue(save.exists)
        if cancelSave {
            reveal(save,in:app);save.tap()
            let systemSave=app.buttons.matching(NSPredicate(format:"label IN %@",["保存","Save","导出","Export"])).firstMatch
            XCTAssertTrue(systemSave.waitForExistence(timeout:20));XCTAssertTrue(systemSave.isEnabled);systemSave.tap()
            let replace=app.buttons.matching(NSPredicate(format:"label IN %@",["替换","Replace"])).firstMatch
            if replace.waitForExistence(timeout:2) { replace.tap() }
            let saved=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label == %@","PDF已保存。"),object:app.staticTexts["memoryPDFStatus"])
            XCTAssertEqual(XCTWaiter.wait(for:[saved],timeout:30),.completed)
            reveal(save,in:app);save.tap()
            let cancel=app.buttons.matching(NSPredicate(format:"label IN %@",["取消","Cancel","关闭","Close"])).firstMatch
            if cancel.waitForExistence(timeout:3) { cancel.tap() }
            else {
                #if os(iOS)
                // iOS26's local-folder save panel uses sheet dismissal instead of a Cancel button.
                let from=app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.09))
                let to=app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.8))
                from.press(forDuration:0.2,thenDragTo:to)
                #else
                XCTFail("No system cancellation control")
                #endif
            }
            let gone=XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == false"),object:systemSave)
            XCTAssertEqual(XCTWaiter.wait(for:[gone],timeout:10),.completed)
            XCTAssertTrue(app.buttons["saveMemoryPDF"].exists)
        }
        let shot=XCTAttachment(screenshot:app.screenshot());shot.name="Stage6-PDF-\(count)";shot.lifetime = .keepAlways;add(shot)
        app.buttons["closeMemoryBook"].tap()
    }
    func testStage6CompleteLifeAndPDF() throws {
        let app=XCUIApplication();let args=["--ui-testing","--stage6-ui-testing"];app.launchArguments=args;app.launch()
        let progress=app.staticTexts["worldProgress"];reveal(progress,in:app)
        guard progress.label=="主线 30/30 · 修复 6/6 · 90微光" else { throw XCTSkip("Prepare the independent stage6-session.json from the Stage5 real-run archive before this case.") }
        let workshop=app.buttons["openWorkshop"];reveal(workshop,in:app);workshop.tap()
        let cancel=app.buttons["cancelDecoration"];reveal(cancel,in:app);cancel.tap()
        XCTAssertEqual(app.staticTexts["worldProgress"].label,"主线 30/30 · 修复 6/6 · 90微光")
        reveal(workshop,in:app);workshop.tap()
        let buy=app.buttons["confirmDecoration"];reveal(buy,in:app);buy.tap()
        XCTAssertEqual(app.staticTexts["workshopBalance"].label,"可用 60微光 · 已拥有 1/10")
        buy.tap();XCTAssertEqual(app.staticTexts["workshopBalance"].label,"可用 60微光 · 已拥有 1/10")
        let right=app.buttons["右侧"];reveal(right,in:app);right.tap();reveal(buy,in:app);buy.tap()
        selectDecoration("chime",in:app);XCTAssertEqual(app.staticTexts["selectedDecoration"].label,"已选：风铃");reveal(buy,in:app);buy.tap()
        XCTAssertEqual(app.staticTexts["workshopBalance"].label,"可用 20微光 · 已拥有 2/10")
        selectDecoration("bench",in:app);XCTAssertEqual(app.staticTexts["selectedDecoration"].label,"已选：长椅");XCTAssertFalse(buy.isEnabled)
        selectDecoration("pot",in:app)
        let unload=app.buttons["removeDecoration"];reveal(unload,in:app);unload.tap()
        XCTAssertEqual(app.staticTexts["decorationStatus"].label,"已收回背包 · 已存档")
        let left=app.buttons["左侧"];reveal(left,in:app);left.tap();reveal(buy,in:app);buy.tap()
        XCTAssertEqual(app.staticTexts["workshopBalance"].label,"可用 20微光 · 已拥有 2/10")
        let decorShot=XCTAttachment(screenshot:app.screenshot());decorShot.name="Stage6-workshop";decorShot.lifetime = .keepAlways;add(decorShot)
        app.buttons["closeWorkshop"].tap()
        let garden=app.buttons["openGarden"];reveal(garden,in:app);garden.tap()
        let first=app.buttons["sow0"];reveal(first,in:app);first.tap()
        XCTAssertEqual(app.staticTexts["plantStage0"].label,"幼苗 · 1/3个活动日")
        let sunflower=app.buttons["flower-sunflower"];reveal(sunflower,in:app);sunflower.tap()
        let second=app.buttons["sow1"];reveal(second,in:app);second.tap()
        XCTAssertEqual(app.staticTexts["plantStage1"].label,"幼苗 · 1/3个活动日")
        let plantShot=XCTAttachment(screenshot:app.screenshot());plantShot.name="Stage6-two-plants";plantShot.lifetime = .keepAlways;add(plantShot)
        app.buttons["closeGarden"].tap()
        let settings=app.buttons["openLifeSettings"];reveal(settings,in:app);settings.tap()
        enableReducedMotion(app)
        app.buttons["savePreferences"].tap();XCTAssertEqual(app.staticTexts["preferencesStatus"].label,"偏好已保存")
        app.buttons["closeLifeSettings"].tap()
        go("足迹",app)
        app.buttons["openWeeklyReview"].tap()
        let promise=app.buttons["savePromise"];reveal(promise,in:app);promise.tap()
        XCTAssertTrue(app.staticTexts["promiseProgress"].label.contains("已达成"))
        app.buttons["closeWeeklyReview"].tap()
        go("岛屿",app)
        let daily=app.buttons["daily-D01"];reveal(daily,in:app);daily.tap()
        let next=app.buttons["viewTutorial"];reveal(next,in:app);next.tap()
        let start=app.buttons["enterPractice"];reveal(start,in:app);start.tap()
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:40));reveal(app.buttons["confirmPrototype"],in:app);app.buttons["confirmPrototype"].tap()
        XCTAssertTrue(app.staticTexts["已到账 0微光 · 日常已记录"].waitForExistence(timeout:10))
        #if os(visionOS)
        app.buttons["closePractice"].tap()
        #else
        let back=app.buttons["returnIsland"];reveal(back,in:app);back.tap()
        #endif
        app.terminate();app.launchArguments=args;app.launch()
        let restored=app.staticTexts["worldProgress"];reveal(restored,in:app);XCTAssertEqual(restored.label,"主线 30/30 · 修复 6/6 · 20微光")
        let again=app.buttons["openGarden"];reveal(again,in:app);again.tap()
        XCTAssertEqual(app.staticTexts["plantStage0"].label,"幼苗 · 1/3个活动日");XCTAssertEqual(app.staticTexts["plantStage1"].label,"幼苗 · 1/3个活动日")
        app.buttons["closeGarden"].tap()
        book(app,count:30)
    }
    func testStage6EmptyBookAndExplicitReset() throws {
        let app=XCUIApplication();app.launchArguments=["--ui-testing","--stage6-ui-testing","--stage6-empty","--reset-test-session"];app.launch()
        let garden=app.buttons["openGarden"];reveal(garden,in:app);garden.tap();XCTAssertTrue(app.otherElements["gardenLocked"].exists || app.staticTexts["gardenLocked"].exists);app.buttons["closeGarden"].tap()
        book(app,count:0)
        go("岛屿",app)
        let settings=app.buttons["openLifeSettings"];reveal(settings,in:app);settings.tap()
        enableReducedMotion(app);app.buttons["savePreferences"].tap();XCTAssertEqual(app.staticTexts["preferencesStatus"].label,"偏好已保存")
        let clear=app.buttons["clearProgress"];reveal(clear,in:app);clear.tap();app.buttons["继续清除"].firstMatch.tap();app.buttons["保留进度"].firstMatch.tap()
        XCTAssertTrue(app.buttons["reduceIslandMotion"].firstMatch.label.contains("已开启"))
        clear.tap();app.buttons["继续清除"].firstMatch.tap();app.buttons["清除全部"].firstMatch.tap()
        app.terminate();app.launchArguments=["--ui-testing","--stage6-ui-testing","--stage6-empty"];app.launch()
        let progress=app.staticTexts["worldProgress"];reveal(progress,in:app);XCTAssertEqual(progress.label,"主线 0/30 · 修复 0/6 · 0微光")
        let check=app.buttons["openLifeSettings"];reveal(check,in:app);check.tap();XCTAssertTrue(app.buttons["reduceIslandMotion"].firstMatch.label.contains("已关闭"))
    }
    func testStage6PartialBookAndMainRegression() throws {
        let app=XCUIApplication();let args=["--ui-testing","--stage6-ui-testing","--stage6-partial"];app.launchArguments=args;app.launch()
        let progress=app.staticTexts["worldProgress"];reveal(progress,in:app)
        guard progress.label=="主线 1/30 · 修复 0/6 · 30微光" else { throw XCTSkip("Prepare stage6-partial.json with one actual completed event before this case.") }
        book(app,count:1)
        go("岛屿",app)
        let begin=app.buttons["startAdventure"];reveal(begin,in:app);begin.tap()
        let next=app.buttons["viewTutorial"];reveal(next,in:app);next.tap()
        let start=app.buttons["enterPractice"];reveal(start,in:app);start.tap()
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:40));reveal(app.buttons["confirmPrototype"],in:app);app.buttons["confirmPrototype"].tap()
        XCTAssertTrue(app.staticTexts["已到账 30微光 · 1枚碎片"].waitForExistence(timeout:10))
        #if os(visionOS)
        app.buttons["closePractice"].tap()
        #else
        let back=app.buttons["returnIsland"];reveal(back,in:app);back.tap()
        #endif
        app.terminate();app.launchArguments=args;app.launch()
        let restored=app.staticTexts["worldProgress"];reveal(restored,in:app);XCTAssertEqual(restored.label,"主线 2/30 · 修复 0/6 · 60微光")
        book(app,count:2)
    }
    func testStage6SavedDailyCardExport() throws {
        let app=XCUIApplication();app.launchArguments=["--ui-testing","--stage6-ui-testing"];app.launch()
        let progress=app.staticTexts["worldProgress"];reveal(progress,in:app)
        guard progress.label=="主线 30/30 · 修复 6/6 · 20微光" else { throw XCTSkip("Run the complete life case first.") }
        let review=app.buttons["reviewLatest"];reveal(review,in:app);review.tap()
        XCTAssertTrue(app.staticTexts["已到账 0微光 · 日常已记录"].waitForExistence(timeout:10))
        let card=app.buttons["openCardExport"];reveal(card,in:app);card.tap()
        let make=app.buttons["exportPNG"];reveal(make,in:app);make.tap()
        let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS %@","1080 × 1440"),object:app.staticTexts["exportStatus"])
        XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:20),.completed)
        let shot=XCTAttachment(screenshot:app.screenshot());shot.name="Stage6-decorated-daily-card";shot.lifetime = .keepAlways;add(shot)
        app.buttons["closePNGExport"].tap();app.buttons["closeStoryReview"].tap()
    }


    func testStage6SavedBookFileExport() throws {
        let app=XCUIApplication();app.launchArguments=["--ui-testing","--stage6-ui-testing"];app.launch()
        let progress=app.staticTexts["worldProgress"];reveal(progress,in:app)
        guard progress.label=="主线 30/30 · 修复 6/6 · 20微光" else { throw XCTSkip("Run the complete life case first.") }
        book(app,count:30,cancelSave:true)
        go("岛屿",app);reveal(progress,in:app)
        XCTAssertEqual(progress.label,"主线 30/30 · 修复 6/6 · 20微光")
    }

}

#if os(iOS)
extension IslandLifeUITests {
    func testBayHome() {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--bay-smoke"]
        app.launch()
        XCTAssertTrue(app.buttons["bayPlace2"].waitForExistence(timeout:12))
        app.buttons["bayPlace2"].tap()
        XCTAssertTrue(app.staticTexts["还没到站的列车"].waitForExistence(timeout:3))
        app.buttons["startAdventure"].tap()
        XCTAssertTrue(app.staticTexts["潮水带来的信"].waitForExistence(timeout:3))
        app.buttons["播放海浪声"].tap()
        XCTAssertTrue(app.buttons["关闭海浪声"].waitForExistence(timeout:3))
        app.buttons["关闭海浪声"].tap()
        app.buttons["放大海湾，可拖动"].tap()
        XCTAssertTrue(app.buttons["回到全景"].waitForExistence(timeout:3))
        app.buttons["回到全景"].tap()
        app.buttons["startAdventure"].tap()
        XCTAssertTrue(app.buttons["storyChoice0"].waitForExistence(timeout:5))
    }
}
#endif
#if os(iOS)
extension IslandLifeUITests {
    func testStage3() {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--stage3-smoke","--reset-test-session"]
        app.launch()
        func capture(_ name:String) {
            let a=XCTAttachment(screenshot:app.screenshot());a.name=name;a.lifetime = .keepAlways;add(a)
        }
        func tap(_ id:String) {
            let b=app.buttons[id].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout:6),id)
            b.tap()
        }
        XCTAssertTrue(app.buttons["openWorkshop"].waitForExistence(timeout:8))
        capture("day")
        tap("openWorkshop")
        let canvas=app.descendants(matching:.any)["furnitureCanvas"].firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout:5))
        canvas.coordinate(withNormalizedOffset:.init(dx:0.60,dy:0.85)).press(forDuration:0.15,thenDragTo:canvas.coordinate(withNormalizedOffset:.init(dx:0.49,dy:0.72)))
        tap("mirrorItem")
        capture("decor")
        tap("closeWorkshop")
        tap("aliChat")
        XCTAssertTrue(app.buttons["今天很累"].waitForExistence(timeout:5))
        tap("今天很累")
        XCTAssertTrue(app.staticTexts["modelSource"].waitForExistence(timeout:8))
        XCTAssertFalse(app.buttons["acceptIdea"].exists)
        tap("只有一分钟")
        XCTAssertTrue(app.buttons["acceptIdea"].waitForExistence(timeout:8))
        XCTAssertTrue(app.staticTexts["modelSource"].label.contains("Core ML"))
        capture("ali")
        tap("acceptIdea")
        XCTAssertTrue(app.buttons["storyChoice0"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["activityChoice2"].isSelected)
    }
}
#endif

#if os(iOS)
extension IslandLifeUITests {
    func testJourney() {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--journey-smoke","--reset-test-session"]
        app.launch()
        func tap(_ id:String) {
            let b=app.buttons[id].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout:6),id)
            b.tap()
        }
        func shot(_ name:String) {
            let a=XCTAttachment(screenshot:app.screenshot())
            a.name=name;a.lifetime = .keepAlways;add(a)
        }
        func active() {
            XCTAssertTrue(app.staticTexts["正在计时"].waitForExistence(timeout:8))
        }
        tap("startAdventure")
        tap("viewTutorial")
        shot("preview")
        tap("enterPractice")
        active()
        XCTAssertTrue(app.staticTexts["00:17"].waitForExistence(timeout:11))
        shot("arms")
        tap("pauseResume")
        let paused=app.staticTexts["remainingTime"].label
        app.terminate()
        app.launchArguments=["--ui-testing","--journey-smoke"]
        app.launch()
        tap("startAdventure")
        XCTAssertTrue(app.staticTexts["已暂停 · 点击继续"].waitForExistence(timeout:5))
        XCTAssertEqual(paused,app.staticTexts["remainingTime"].label)
        tap("更换活动")
        let scroll=app.scrollViews["prototypeScroll"]
        scroll.swipeUp(velocity:.slow)
        tap("activityChoice0")
        tap("viewTutorial")
        shot("walk")
        tap("返回")
        scroll.swipeUp(velocity:.slow)
        tap("activityChoice1")
        tap("viewTutorial")
        tap("enterPractice")
        active()
        shot("train")
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:32))
        shot("arrived")
        tap("再练30秒")
        active()
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:38))
        tap("稍后确认")
        tap("startAdventure")
        tap("confirmPrototype")
        XCTAssertTrue(app.staticTexts["已到账 30微光 · 1枚碎片"].waitForExistence(timeout:6))
        shot("reward")
        tap("returnIsland")
    }
}
#endif

#if os(iOS)
extension IslandLifeUITests {
    func testStationArrival() {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--journey-smoke","--reset-test-session"]
        app.launch()
        app.buttons["startAdventure"].tap()
        app.scrollViews["prototypeScroll"].swipeUp(velocity:.slow)
        app.buttons["activityChoice1"].tap()
        app.buttons["viewTutorial"].tap()
        app.buttons["enterPractice"].tap()
        XCTAssertTrue(app.staticTexts["00:17"].waitForExistence(timeout:24))
        let shot=XCTAttachment(screenshot:app.screenshot())
        shot.name="rail";shot.lifetime = .keepAlways;add(shot)
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:23))
        let end=XCTAttachment(screenshot:app.screenshot())
        end.name="platform";end.lifetime = .keepAlways;add(end)
    }
}
#endif
#if os(iOS)
extension IslandLifeUITests {
    func testLightChapter() {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--light-smoke","--reset-test-session","-journeyMusic","YES"]
        app.launch()
        func tap(_ id:String){
            let button=app.buttons[id].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout:6),id)
            button.tap()
        }
        func capture(_ name:String){
            let a=XCTAttachment(screenshot:app.screenshot());a.name=name;a.lifetime = .keepAlways;add(a)
        }
        for index in 1...5 {
            tap("startAdventure")
            if index==3 {tap("storyChoice1")}
            tap("viewTutorial")
            if index==1 {
                let title=app.staticTexts["trackName"]
                var names:Set<String>=[title.label]
                for _ in 0..<2 {tap("nextTrack");names.insert(title.label)}
                XCTAssertEqual(names.count,3)
            }
            tap("enterPractice")
            XCTAssertTrue(app.staticTexts["正在计时"].waitForExistence(timeout:9))
            if index==1 {
                capture("music")
                tap("pauseResume")
                let song=app.staticTexts["trackName"].label
                tap("pauseResume")
                XCTAssertEqual(song,app.staticTexts["trackName"].label)
            }
            XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:36))
            tap("confirmPrototype")
            XCTAssertTrue(app.staticTexts["rewardReceipt"].waitForExistence(timeout:4))
            Thread.sleep(forTimeInterval:index==5 ? 6.4:2.6)
            capture("event-\(index)")
            tap("returnIsland")
        }
        XCTAssertTrue(app.staticTexts["站台上的旧钟"].waitForExistence(timeout:6))
        capture("newFriend")
    }
}
#endif
#if os(iOS)
extension IslandLifeUITests {
    func testNaturalMusicTransition() {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--light-smoke","--reset-test-session","-journeyMusic","YES"]
        app.launch()
        app.buttons["startAdventure"].tap()
        app.scrollViews["prototypeScroll"].swipeUp(velocity:.slow)
        app.buttons["activityChoice0"].tap()
        app.buttons["viewTutorial"].tap()
        app.buttons["enterPractice"].tap()
        XCTAssertTrue(app.staticTexts["正在计时"].waitForExistence(timeout:8))
        let name=app.staticTexts["trackName"]
        let first=name.label
        XCTAssertFalse(first.isEmpty)
        let changed=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label != %@",first),object:name)
        XCTAssertEqual(XCTWaiter.wait(for:[changed],timeout:55),.completed)
        XCTAssertTrue(app.staticTexts["正在计时"].exists)
        XCTAssertFalse(app.staticTexts["音乐暂时无法播放，计时仍在继续。"].exists)
        app.buttons["pauseResume"].tap()
    }
}
#endif
#if os(iOS)
extension IslandLifeUITests {
    func testStationChapter() throws {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--station-smoke"]
        let data=try XCTUnwrap(ProcessInfo.processInfo.environment["WALKQUEST_DEMO"] ?? Self.stationFixture)
        app.launchEnvironment["WALKQUEST_DEMO"]=data
        app.launch()
        func tap(_ id:String){
            let button=app.buttons[id].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout:6),id)
            button.tap()
        }
        func capture(_ name:String){
            let a=XCTAttachment(screenshot:app.screenshot());a.name=name;a.lifetime = .keepAlways;add(a)
        }
        tap("startAdventure");tap("viewTutorial");tap("enterPractice")
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:36))
        tap("confirmPrototype")
        XCTAssertTrue(app.staticTexts["rewardReceipt"].waitForExistence(timeout:4))
        Thread.sleep(forTimeInterval:7)
        capture("ending");tap("returnIsland")
        Thread.sleep(forTimeInterval:1)
        capture("station");tap("visitPostman")
        Thread.sleep(forTimeInterval:1)
        capture("letter");tap("回岛")
        app.tabBars.buttons["运动"].tap()
        tap("旅程")
        XCTAssertTrue(app.buttons["daily-D04"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["daily-D04"].isEnabled)
        capture("after62")
        tap("daily-D04")
        XCTAssertTrue(app.buttons["viewTutorial"].waitForExistence(timeout:5))
        tap("保留并回岛")
        app.tabBars.buttons["足迹"].tap()
        tap("openMemoryBook");tap("generateMemoryPDF")
        XCTAssertTrue(app.buttons["saveMemoryPDF"].waitForExistence(timeout:12))
        capture("pdf")
    }
    static var stationFixture:String? {
        let url=Bundle(for:IslandLifeUITests.self).url(forResource:"StationDemo",withExtension:"json")
        return url.flatMap{try? Data(contentsOf:$0).base64EncodedString()}
    }
}
#endif
#if os(iOS)
extension IslandLifeUITests {
    func testBayJournal() throws {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--station-smoke"]
        let data=try XCTUnwrap(Data(base64Encoded:XCTUnwrap(Self.stationFixture)))
        var fixture=try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        var records=try XCTUnwrap(fixture["receipts"] as? [[String:Any]])
        var cal=Calendar(identifier:.gregorian)
        cal.timeZone=try XCTUnwrap(TimeZone(identifier:XCTUnwrap(fixture["rewardTimeZone"] as? String)))
        let now=Date()
        for i in records.indices {
            let d=cal.date(byAdding:.day,value:i-records.count+1,to:now)!
            let parts=cal.dateComponents([.year,.month,.day],from:d)
            records[i]["confirmedAt"]=d.timeIntervalSinceReferenceDate
            records[i]["rewardDay"]=String(format:"%04d-%02d-%02d",parts.year!,parts.month!,parts.day!)
        }
        fixture["receipts"]=records
        app.launchEnvironment["WALKQUEST_DEMO"]=try JSONSerialization.data(withJSONObject:fixture).base64EncodedString()
        app.launch()
        func tap(_ id:String){
            let button=app.buttons[id].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout:4),id)
            button.tap()
        }
        func capture(_ name:String){
            Thread.sleep(forTimeInterval:0.55)
            let a=XCTAttachment(screenshot:app.screenshot());a.name=name;a.lifetime = .keepAlways;add(a)
        }
        XCTAssertTrue(app.buttons["changeShore"].waitForExistence(timeout:6))
        capture("home62")
        let a=app.coordinate(withNormalizedOffset:.init(dx:0.84,dy:0.37))
        a.press(forDuration:0.06,thenDragTo:app.coordinate(withNormalizedOffset:.init(dx:0.12,dy:0.37)))
        capture("far62")
        tap("futurePlace3");tap("知道了");tap("futurePlace4");tap("知道了")
        tap("returnBay")
        XCTAssertTrue(app.buttons["startAdventure"].waitForExistence(timeout:4))
        app.tabBars.buttons["运动"].tap()
        tap("旅程");capture("story62");tap("chapterList");capture("chapters62")
        tap("chapter-3");tap("知道了");tap("chapter-1")
        tap("event-C01E03")
        XCTAssertTrue(app.staticTexts["rewardReceipt"].waitForExistence(timeout:4))
        tap("closeStoryReview")
        tap("回到当前章节")
        tap("日常");capture("daily62")
        app.tabBars.buttons["足迹"].tap()
        capture("stats67");tap("活动日历");capture("calendar62");tap("previousMonth");tap("nextMonth")
        tap("allMonth");tap("receipt-C02E04");tap("closeStoryReview");tap("closeStoryReview")
        tap("收藏");capture("shelf62")
        tap("shelf-ticket");capture("ticket62");tap("closeStoryReview")
        tap("shelf-photo");tap("wallpaper-1")
        let png=app.buttons["exportPNG"]
        XCTAssertTrue(png.waitForExistence(timeout:6))
        if !png.isHittable {app.scrollViews["pngExportScroll"].swipeUp()}
        png.tap()
        XCTAssertTrue(app.buttons["savePNG"].waitForExistence(timeout:10))
        tap("closePNGExport");tap("closeStoryReview")
        app.tabBars.buttons["运动"].tap()
        tap("故事")
        tap("continueStory")
        XCTAssertTrue(app.staticTexts["汽笛响起的傍晚"].waitForExistence(timeout:5))
    }
}
#endif
#if os(iOS)
extension IslandLifeUITests {
    func testMovementFirst() {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--reset-test-session","--station-smoke"]
        app.launch()
        func tap(_ id:String){
            let b=app.buttons[id].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout:6),id)
            b.tap()
        }
        func shot(_ name:String){
            Thread.sleep(forTimeInterval:0.65)
            let a=XCTAttachment(screenshot:app.screenshot());a.name=name+"67";a.lifetime = .keepAlways;add(a)
        }
        XCTAssertTrue(app.buttons["homeMovement"].waitForExistence(timeout:6))
        shot("home");tap("homeMovement")
        shot("today");tap("goalEditor");tap("goal-5");tap("saveGoal")
        tap("运动库");shot("library")
        tap("library-walk");shot("walk")
        tap("保留并回岛")
        tap("library-arms");shot("prepare")
        tap("enterPractice")
        XCTAssertTrue(app.staticTexts["正在计时"].waitForExistence(timeout:8))
        shot("active")
        tap("pauseResume");tap("pauseResume")
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:36))
        tap("confirmPrototype")
        XCTAssertTrue(app.staticTexts["workoutResult"].waitForExistence(timeout:6))
        shot("earned")
        tap("returnIsland")
        app.tabBars.buttons["运动"].tap()
        tap("今日计划")
        shot("updated");tap("planChat");tap("只有五分钟，想动动")
        XCTAssertTrue(app.buttons["adoptPlan"].waitForExistence(timeout:15))
        shot("coach");tap("adoptPlan")
        app.tabBars.buttons["足迹"].tap()
        shot("week");tap("本月");shot("month");tap("活动日历");shot("date")
        tap("收藏");shot("keepsakes")
    }
}
#endif
#if os(iOS)
extension IslandLifeUITests {
    func testPlanProgress() throws {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--station-smoke"]
        let data=try XCTUnwrap(Data(base64Encoded:XCTUnwrap(Self.stationFixture)))
        var fixture=try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        var rows=try XCTUnwrap(fixture["receipts"] as? [[String:Any]])
        let kinds=["arms","walk","stretch","ankle","walk","squat","march","shoulder","march"]
        let minutes=[5,10,7,4,12,3,10,2,4]
        var cal=Calendar(identifier:.gregorian)
        cal.timeZone=try XCTUnwrap(TimeZone(identifier:XCTUnwrap(fixture["rewardTimeZone"] as? String)))
        for i in rows.indices {
            let d=cal.date(byAdding:.day,value:min(0,i-7),to:Date())!
            let parts=cal.dateComponents([.year,.month,.day],from:d)
            rows[i]["confirmedAt"]=d.timeIntervalSinceReferenceDate
            rows[i]["rewardDay"]=String(format:"%04d-%02d-%02d",parts.year!,parts.month!,parts.day!)
            rows[i]["kind"]=kinds[i];rows[i]["activityKind"]=kinds[i]
            rows[i]["activeSeconds"]=minutes[i]*60
            rows[i]["amount"]=minutes[i]*5+(i==8 ? 0:10)+(minutes[i]>=10 ? 20:0)
        }
        fixture["receipts"]=rows
        fixture.removeValue(forKey:"session")
        app.launchEnvironment["WALKQUEST_DEMO"]=try JSONSerialization.data(withJSONObject:fixture).base64EncodedString()
        app.launch()
        func capture(_ name:String) {
            Thread.sleep(forTimeInterval:0.7)
            let s=XCTAttachment(screenshot:app.screenshot());s.name=name+"67";s.lifetime = .keepAlways;add(s)
        }
        XCTAssertTrue(app.buttons["homeMovement"].waitForExistence(timeout:6))
        capture("demoHome")
        app.buttons["homeMovement"].tap()
        XCTAssertTrue(app.buttons["startPlan"].waitForExistence(timeout:6))
        capture("demoPlan")
        app.buttons["startPlan"].tap()
        XCTAssertTrue(app.buttons["enterPractice"].waitForExistence(timeout:5))
        capture("demoPrep")
        app.buttons["返回"].tap()
        app.tabBars.buttons["足迹"].tap()
        XCTAssertTrue(app.staticTexts["periodMotion"].waitForExistence(timeout:5))
        capture("demoWeek")
        app.buttons["本月"].tap()
        capture("demoMonth")
        app.buttons["活动日历"].tap()
        capture("demoCalendar")
        app.tabBars.buttons["运动"].tap()
        app.buttons["运动库"].tap()
        app.buttons["library-gaze"].tap()
        XCTAssertTrue(app.buttons["enterPractice"].waitForExistence(timeout:5))
        capture("restPrep")
    }
}
#endif
#if os(iOS)
extension IslandLifeUITests {
    func testDayPlan() throws {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--station-smoke","--reset-test-session"]
        func capture(_ name:String) {
            Thread.sleep(forTimeInterval:0.7)
            let s=XCTAttachment(screenshot:app.screenshot());s.name=name+"68";s.lifetime = .keepAlways;add(s)
        }
        func tap(_ id:String) throws {
            let b=app.buttons[id].firstMatch
            guard b.waitForExistence(timeout:14) else {throw NSError(domain:id,code:1)}
            b.tap()
        }
        app.launch()
        try tap("startAdventure")
        capture("plan")
        try tap("运动库")
        capture("library")
        try tap("library-march")
        try tap("seconds-60")
        try tap("saveDuration")
        try tap("今日计划")
        try tap("edit-0")
        try tap("下移")
        XCTAssertTrue(app.buttons["startPlan"].label.contains("原地踏步"))
        try tap("planChat")
        try tap("只有五分钟，想动动")
        XCTAssertTrue(app.buttons["adoptPlan"].waitForExistence(timeout:15))
        capture("coach")
        try tap("adoptPlan")
        capture("adopt")
        try tap("旅程")
        capture("journey")
        try tap("continueStory")
        try tap("startPlan")
        capture("prep")
        try tap("返回")
        app.terminate()
        let raw=try XCTUnwrap(Data(base64Encoded:XCTUnwrap(Self.stationFixture)))
        var data=try XCTUnwrap(JSONSerialization.jsonObject(with:raw) as? [String:Any])
        var row=try XCTUnwrap((data["receipts"] as? [[String:Any]])?.first)
        let df=DateFormatter()
        df.dateFormat="yyyy-MM-dd";df.timeZone=TimeZone.current
        let today=df.string(from:Date())
        data["rewardTimeZone"]=TimeZone.current.identifier
        row["confirmedAt"]=Date().timeIntervalSinceReferenceDate
        row["rewardDay"]=today;row["activeSeconds"]=596;row["eventID"]="D05";row["sourceKey"]="free:test";row["amount"]=55
        data["receipts"]=[row];data.removeValue(forKey:"session")
        let items:[[String:Any]]=["arms","march"].map{["kind":$0,"seconds":2,"id":UUID().uuidString]}
        data["schedule"]=["items":items,"date":today,"ordered":true,"start":596] as [String:Any]
        app.launchEnvironment["WALKQUEST_DEMO"]=try JSONSerialization.data(withJSONObject:data).base64EncodedString()
        app.launch()
        try tap("homeMovement");try tap("startPlan")
        try tap("enterPractice");try tap("confirmPrototype")
        capture("first")
        try tap("nextItem");try tap("enterPractice")
        XCTAssertTrue(app.buttons["confirmPrototype"].waitForExistence(timeout:12))
        capture("choice")
        try tap("confirmPrototype")
        capture("last")
        try tap("returnPlan")
        capture("done")
    }
}
#endif
#if os(iOS)
extension IslandLifeUITests {
    func testSevenExportSettings() throws {
        let app=XCUIApplication()
        app.launchArguments=["--ui-testing","--station-smoke","--reset-test-session"]
        app.launchEnvironment["WALKQUEST_DEMO"]=try XCTUnwrap(Self.stationFixture)
        app.launch()
        func tap(_ id:String) {
            let b=app.buttons[id].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout:8),id)
            b.tap()
        }
        XCTAssertTrue(app.buttons["homeMovement"].waitForExistence(timeout:8))
        app.coordinate(withNormalizedOffset:CGVector(dx:0.13,dy:0.09)).tap()
        tap("小岛设置")
        tap("reduceIslandMotion");tap("savePreferences")
        XCTAssertTrue(app.staticTexts["preferencesStatus"].label.contains("已保存"))
        tap("clearProgress");tap("continueClear");tap("保留进度");tap("closeLifeSettings")
        app.tabBars.buttons["足迹"].tap()
        tap("收藏");tap("shelf-photo");tap("wallpaper-1")
        let png=app.buttons["exportPNG"]
        XCTAssertTrue(png.waitForExistence(timeout:8))
        if !png.isHittable {app.scrollViews["pngExportScroll"].swipeUp()}
        png.tap()
        XCTAssertTrue(app.buttons["savePNG"].waitForExistence(timeout:12))
        tap("closePNGExport");tap("closeStoryReview")
        tap("openMemoryBook");tap("generateMemoryPDF")
        XCTAssertTrue(app.buttons["saveMemoryPDF"].waitForExistence(timeout:15))
        tap("closeMemoryBook")
    }
}
#endif

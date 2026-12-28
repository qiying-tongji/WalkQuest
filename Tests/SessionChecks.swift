import Foundation

@main struct SessionChecks {
    @MainActor static func main() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("WalkQuest-checks-\(UUID())")
        defer { try? FileManager.default.removeItem(at:root) }
        var clock=0.0
        var fails=false
        let file=root.appendingPathComponent("save.json")
        let store=SessionStore(file:file,uptime:{clock},writer:{ data,url in
            if fails { throw CocoaError(.fileWriteOutOfSpace) }
            try data.write(to:url,options:.atomic)
        })
        func check(_ condition: @autoclosure () -> Bool,_ label:String) {
            precondition(condition(),label);print("PASS: \(label)")
        }
        store.beginPreview();check(store.session?.phase == .preview,"preview created")
        clock += 20;store.tick();check(store.session?.activeSeconds == 0,"preview excludes time")
        store.configure(kind:.arms,easy:false,choice:1)
        store.start();clock += 3;store.tick();check(store.session?.activeSeconds == 0,"preparation excludes time")
        clock += 36;store.tick();store.pause()
        check(abs(store.session!.progress-0.75)<0.0001,"36/48 seconds is 75 percent")
        clock += 100;store.tick();check(store.session?.activeSeconds == 36,"paused time excluded")
        store.configure(kind:.march,easy:false,choice:1)
        check(store.session?.remaining == 15,"switch at 75 percent leaves 15 seconds")
        store.start();clock += 3;store.tick();clock += 7.5;store.tick();store.pause()
        store.configure(kind:.walk,easy:false,choice:1)
        check(store.session?.remaining == 38,"87.5 percent switch rounds to 38 seconds")
        check(abs(store.session!.progress-0.875)<0.0001,"switch alone never increases progress")
        store.start();clock += 3;store.tick();clock += 5;store.tick()
        let active=store.session!.activeSeconds
        let recovered=SessionStore(file:file,uptime:{clock})
        check(recovered.session?.phase == .paused,"restart recovers active snapshot as paused")
        clock += 1000;recovered.tick();check(recovered.session?.activeSeconds == active,"restart never imports closed time")
        store.pause();store.start();clock += 3;store.tick();clock += 40;store.tick()
        check(store.session?.phase == .awaitingConfirmation,"goal requires confirmation")
        check(store.balance == 0 && store.receipt == nil,"goal alone gives no reward")
        let pending=SessionStore(file:file,uptime:{clock})
        check(pending.session?.phase == .awaitingConfirmation,"pending confirmation survives restart")
        store.extend();check(store.session?.progress == 1 && store.session?.remaining == 30,"extension keeps completed progress")
        store.start();clock += 3;store.tick();clock += 30;store.tick()
        fails=true
        check(store.confirm() == nil && store.balance == 0,"write failure rolls back entire settlement")
        fails=false
        let receipt=store.confirm()!
        check(receipt.choice == 1 && store.balance == 30,"confirm saves choice and reward")
        check(store.confirm()?.id == receipt.id && store.balance == 30,"duplicate confirm returns same receipt")
        let complete=SessionStore(file:file)
        check(complete.receipt?.id == receipt.id && complete.balance == 30,"receipt and balance survive restart")
        complete.beginPreview();check(complete.session?.phase == .completed,"completed event cannot start twice")
        let fresh=SessionStore(file:root.appendingPathComponent("abandon.json"))
        fresh.beginPreview();fresh.abandon();check(fresh.session == nil,"abandon removes unfinished session")
        let broken=root.appendingPathComponent("broken.json")
        try Data("bad save".utf8).write(to:broken)
        let corrupt=SessionStore(file:broken);corrupt.beginPreview()
        check(corrupt.loadBlocked && (try? Data(contentsOf:broken)) == Data("bad save".utf8),"corrupt save is preserved without overwrite")
        let customFile=root.appendingPathComponent("custom.json")
        let custom=SessionStore(file:customFile,uptime:{clock})
        custom.beginPreview()
        custom.configure(kind:.timed,easy:true,choice:0,activityKind:.arms,customSeconds:180)
        check(custom.session?.remaining == 180,"custom timer uses chosen three minutes")
        let customRestored=SessionStore(file:customFile,uptime:{clock})
        check(customRestored.session?.activityKind == .arms && customRestored.session?.kind == .timed,"activity and timing mode restore independently")
        custom.start();clock += 3;custom.tick();clock += 180;custom.tick()
        let customReceipt=custom.confirm()
        check(customReceipt?.activityKind == .arms && customReceipt?.recording == "自由计时＋本人确认","free timing records actual activity without tutorial counts")
        let chapterFile=root.appendingPathComponent("chapter.json")
        var chapterFailure=false
        let chapter=SessionStore(file:chapterFile,uptime:{clock},writer:{data,url in
            if chapterFailure { throw CocoaError(.fileWriteOutOfSpace) }
            try data.write(to:url,options:.atomic)
        })
        for index in 0..<5 {
            chapter.advanceIfCompleted()
            check(chapter.session?.eventID == ChapterOne.events[index].id,"event order \(index+1)")
            chapter.configure(kind:.arms,easy:true,choice:1)
            chapter.start();clock += 3;chapter.tick();clock += 24;chapter.tick()
            check(chapter.completedCount == index,"goal does not unlock scene \(index+1)")
            if index == 4 {
                chapterFailure=true
                check(chapter.confirm() == nil && !chapter.chapterComplete,"chapter unlock rolls back on failed write")
                chapterFailure=false
            }
            let r=chapter.confirm()!
            check(r.amount == (index < 3 ? 30 : 0),"daily cap reward \(index+1)")
            check(chapter.completedCount == index+1,"fragment persisted \(index+1)")
            let reloaded=SessionStore(file:chapterFile)
            check(reloaded.completedCount == index+1,"scene reconstructs after restart \(index+1)")
            check(chapter.confirm()?.id == r.id,"per-event receipt deduplicated \(index+1)")
        }
        check(chapter.balance == 90 && chapter.chapterComplete && chapter.nextEvent?.id == "C02E01","five events complete at 90 coins")
        check(chapter.flagIsBlue,"flag choice remains blue")
        let final=SessionStore(file:chapterFile)
        check(final.chapterComplete && final.flagIsBlue && final.archive.receipts.count == 5,"chapter rewards reconstruct atomically")
        let skipFile=root.appendingPathComponent("skip.json")
        var skip=SessionArchive();var skipping=ActivitySession();skipping.eventID="C01E03";skipping.phase = .awaitingConfirmation
        skip.session=skipping;try JSONEncoder().encode(skip).write(to:skipFile)
        let skipped=SessionStore(file:skipFile)
        check(skipped.confirm() == nil && skipped.balance == 0,"cannot settle a locked event")
        print("All session checks passed")
    }
}

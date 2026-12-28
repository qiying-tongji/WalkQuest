import Foundation

@main struct LifeChecks {
    @MainActor static func main() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("WalkQuest-life-\(UUID())");try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true);defer {try? FileManager.default.removeItem(at:root)}
        var count=0
        func check(_ value:@autoclosure ()->Bool,_ label:String) { precondition(value(),label);count += 1;print("PASS: \(label)") }
        var clock=0.0
        var date=Date(timeIntervalSince1970:1_767_000_000)
        var diskFails=false
        func make(_ name:String)->SessionStore { SessionStore(file:root.appendingPathComponent(name+".json"),uptime:{clock},date:{date},writer:{data,url in if diskFails {throw CocoaError(.fileWriteOutOfSpace)};try data.write(to:url,options:.atomic)}) }
        @discardableResult func finish(_ s:SessionStore)->CompletionReceipt {
            s.configure(kind:.arms,easy:true,choice:1);s.start();clock += 3;s.tick();clock += 24;s.tick();return s.confirm()!
        }
        func fund(_ s:SessionStore,events:Int=30,separateDays:Bool=true) {
            for _ in 0..<events { if separateDays {date=date.addingTimeInterval(86400)};s.advanceIfCompleted();_ = finish(s) }
        }
        let fresh=make("fresh")
        let bay=make("furniture")
        fund(bay,events:30)
        for item in DecorationItem.allCases {
            let obj=DecorationPlacement(item:item,chapter:1,slot:0,x:0.26,y:0.61,zoom:1.3,flipped:true)
            check(bay.storeFurniture(obj),"free placement \\(item)")
        }
        let saved=make("furniture")
        check(saved.life.placements.count==10 && saved.balance==340 && saved.life.placements.allSatisfy{$0.flipped==true && $0.u==0.26 && $0.v==0.61 && $0.size==1.3},"10 objects persist mirrored and scaled")
        var moved=saved.life.placements[0];moved.move(0.61,0.83);moved.flipped=false
        check(saved.storeFurniture(moved) && make("furniture").balance==340,"free edit")
        moved.x=2
        check(!saved.storeFurniture(moved),"reject invalid move")
        check(fresh.life.purchases.isEmpty && fresh.life.plants.isEmpty && fresh.balance==0,"old/missing additive life fields default to empty")
        check(DecorationItem.allCases.count==10 && DecorationItem.allCases.reduce(0){$0+$1.price}==560,"ten original fixed-price items total 560")
        check(!fresh.purchaseAndPlace(.pot,chapter:1,slot:0) && fresh.balance==0,"insufficient funds cannot purchase")
        check(!fresh.purchaseAndPlace(.pot,chapter:2,slot:0),"locked location cannot be decorated")
        check(!fresh.sow(.daisy,slot:0),"garden locked before third chapter")
        check(!fresh.beginDaily("D01") && !fresh.beginDaily("D99"),"daily prerequisites and unknown IDs rejected")
        check(!fresh.chapterUnlocked(0) && !fresh.chapterUnlocked(7),"unknown chapters cannot be used as decoration slots")
        fresh.beginPreview();check(!fresh.beginDaily("D01"),"cannot replace unfinished main session")

        let rich=make("rich");fund(rich)
        check(rich.balance==900 && rich.storyComplete,"natural main receipts across days provide 900 earned light")
        let earned=rich.totalEarned
        for item in DecorationItem.allCases {
            check(rich.purchaseAndPlace(item,chapter:1,slot:item.index%3),"purchase \(item.title)")
            let after=rich.balance;let spent=rich.life.spent
            check(rich.purchaseAndPlace(item,chapter:2,slot:item.index%3) && rich.balance==after && rich.life.spent==spent,"repeat click/owned relocation is free \(item.title)")
            let reload=SessionStore(file:root.appendingPathComponent("rich.json"));check(reload.life.purchases.count==item.index+1 && reload.balance==after,"purchase durable \(item.title)")
        }
        check(rich.life.purchases.count==10 && rich.life.spent==560 && rich.balance==340 && rich.totalEarned==earned,"inventory and ledger reconcile after all ten purchases")
        check(Set(rich.life.placements.map{"\($0.chapter):\($0.slot)"}).count==rich.life.placements.count,"one item per fixed location slot")
        check(rich.removeDecoration(.pot) && rich.life.purchases.count==10 && rich.balance==340,"unload keeps purchased inventory and balance")
        check(!rich.purchaseAndPlace(.chime,chapter:1,slot:3) && !rich.purchaseAndPlace(.chime,chapter:0,slot:0),"invalid placements rejected")
        let oldPlacement=rich.life.placements
        diskFails=true
        check(!rich.purchaseAndPlace(.chime,chapter:3,slot:0) && rich.life.placements==oldPlacement,"failed move rolls back placement")
        check(!rich.sow(.daisy,slot:0) && rich.life.plants.isEmpty,"failed seed write leaves slot empty")
        check(!rich.setPreferences(name:"海风岛",reduceMotion:true) && rich.life.preferences.islandName=="微光岛","failed preference write rolls back")
        diskFails=false
        check(rich.sow(.daisy,slot:0) && rich.sow(.sunflower,slot:1),"two independent free plant slots")
        check(rich.life.plants.allSatisfy{$0.stage==1},"sowing date with existing confirmed activity counts once")
        check(!rich.sow(.sunflower,slot:0) && !rich.sow(.daisy,slot:2),"immature plants and third slot cannot be replaced")
        let beforeDailyCount=rich.archive.receipts.count
        check(rich.beginDaily("D02"),"unlocked garden daily starts after ending")
        let first=finish(rich)
        check(first.amount==10 && first.isDaily && rich.completedCount==30 && rich.repairCount==6,"daily gives light without main fragments or repair changes")
        check(rich.confirm()?.id==first.id && rich.archive.receipts.count==beforeDailyCount+1,"daily duplicate confirm deduplicated by session ID")
        check(rich.life.plants.allSatisfy{$0.stage==1},"second same-day session does not grow plants twice")
        date=date.addingTimeInterval(86400)
        check(rich.beginDaily("D01"),"daily can repeat on new day")
        rich.configure(kind:.arms,easy:true,choice:0);rich.start();clock += 3;rich.tick();clock += 24;rich.tick()
        diskFails=true
        check(rich.confirm()==nil && rich.life.plants.allSatisfy{$0.stage==1},"failed confirmation rolls back plant growth and reward atomically")
        diskFails=false
        let day2=rich.confirm()!
        check(rich.life.plants.allSatisfy{$0.stage==2} && day2.amount==10,"new confirmed day grows both plants one stage")
        let savedGarden=SessionStore(file:root.appendingPathComponent("rich.json"))
        check(savedGarden.life.plants.allSatisfy{$0.stage==2},"growth restored after restart")
        date=date.addingTimeInterval(10*86400)
        check(rich.life.plants.allSatisfy{$0.stage==2},"ten rest days neither grow nor wilt plants")
        check(rich.beginDaily("D03"),"post office daily starts")
        _=finish(rich);check(rich.life.plants.allSatisfy{$0.stage==3},"third distinct confirmed date blooms")
        let beforeReplant=rich.balance
        check(rich.sow(.sunflower,slot:0) && rich.life.plants.first{$0.id==0}?.stage==1 && rich.life.plants.first{$0.id==1}?.stage==3 && rich.balance==beforeReplant,"free mature replant affects only selected slot, no crop reward")
        date=date.addingTimeInterval(86400)
        check(rich.sow(.daisy,slot:1) && rich.life.plants.first{$0.id==1}?.stage==0,"sowing on a day without confirmed activity remains seed")
        check(rich.beginDaily("D02"),"new daily allowed after mature replant")
        _=finish(rich)
        check(rich.life.plants.first{$0.id==1}?.stage==1,"new seed grows only on actual confirmation date")
        let start=rich.archive.receipts.count
        for i in 0..<3 {check(rich.beginDaily("D02"),"repeat same daily \(i)");let r=finish(rich);check(r.amount==(i<2 ? 10 : 0),"only first three daily confirmations pay \(i)")}
        check(Set(rich.archive.receipts.suffix(4).map(\.sourceKey)).count==4 && rich.archive.receipts.count==start+3,"repeating daily has unique receipts rather than event-key deduplication")
        check(rich.completedCount==30 && rich.residents.count==4 && rich.nextEvent==nil,"daily never creates seventh chapter or duplicate residents")

        let capped=make("capped");fund(capped,events:5,separateDays:false)
        check(capped.balance==90 && capped.purchaseAndPlace(.flowerbed,chapter:1,slot:1) && capped.balance==10,"real purchase consumes available balance")
        check(!capped.purchaseAndPlace(.pot,chapter:1,slot:0) && capped.life.purchases.count==1,"cannot overspend after first purchase")
        check(capped.beginDaily("D01"),"daily still allowed at daily cap")
        check(finish(capped).amount==0 && capped.balance==10,"spending does not restore daily earning allowance")
        date=date.addingTimeInterval(86400)
        capped.advanceIfCompleted();check(finish(capped).amount==30,"next-day main reward")
        capped.advanceIfCompleted();check(finish(capped).amount==30,"second next-day main reward")
        check(capped.beginDaily("D01"),"mix main and free activity")
        check(finish(capped).amount==10,"two main plus free totals seventy")
        capped.advanceIfCompleted();check(capped.estimatedReward==20,"main estimate uses shared remaining allowance")
        check(finish(capped).amount==20,"partial main grant capped to twenty, not thirty")
        check(capped.beginDaily("D01") && finish(capped).amount==0,"free daily after shared ninety cap records zero")

        let rollback=make("rollback");fund(rollback,events:2)
        diskFails=true
        check(!rollback.purchaseAndPlace(.pot,chapter:1,slot:0) && rollback.balance==60 && rollback.life.purchases.isEmpty,"failed purchase never deducts or creates inventory")
        diskFails=false
        check(rollback.purchaseAndPlace(.pot,chapter:1,slot:0) && rollback.balance==30,"retry purchase succeeds once")
        check(rollback.setPromise(title:"周末校园摄影",target:3),"save personal promise")
        let balance=rollback.balance;let events=rollback.completedCount
        check(!rollback.setPromise(title:"   ",target:3) && !rollback.setPromise(title:"目标",target:0),"invalid promise rejected")
        check(rollback.cancelPromise() && rollback.life.promise==nil && rollback.balance==balance && rollback.completedCount==events,"cancel promise has no story or financial effect")
        check(rollback.setPreferences(name:"海风小岛",reduceMotion:true),"save island name and reduced motion")
        let prefs=SessionStore(file:root.appendingPathComponent("rollback.json"));check(prefs.life.preferences.islandName=="海风小岛" && prefs.life.preferences.reduceMotion,"preferences restored")
        check(!rollback.setPreferences(name:" ",reduceMotion:false),"blank island name rejected")
        diskFails=true
        check(!rollback.clearAllProgress() && rollback.completedCount==2 && rollback.life.purchases.count==1,"failed reset preserves receipts and purchases")
        diskFails=false
        check(rollback.clearAllProgress() && rollback.completedCount==0 && rollback.life.purchases.isEmpty && rollback.session==nil,"explicit reset atomically clears all related data")
        check(SessionStore(file:root.appendingPathComponent("rollback.json")).balance==0,"reset survives restart")

        // Calendar uses persisted reward zone and Monday-to-Sunday boundaries, not locale defaults.
        var cal=Calendar(identifier:.gregorian);cal.timeZone=TimeZone(identifier:"Asia/Shanghai")!
        func at(_ day:Int,_ hour:Int=12,_ minute:Int=0)->Date { cal.date(from:DateComponents(year:2026,month:12,day:day,hour:hour,minute:minute))! }
        var sample=rich.archive;sample.rewardTimeZone="Asia/Shanghai"
        sample.receipts=Array(sample.receipts.prefix(4))
        sample.life=nil;sample.session=nil
        for i in sample.receipts.indices {sample.receipts[i].confirmedAt=at(21+i);sample.receipts[i].rewardDay=String(format:"2026-12-%02d",21+i)}
        let weekFile=root.appendingPathComponent("week.json");try JSONEncoder().encode(sample).write(to:weekFile)
        date=at(27,23,59)
        let week=SessionStore(file:weekFile,uptime:{clock},date:{date})
        check(week.weekReceipts.count==4 && week.weekDays==4,"Sunday still belongs to Monday-start week in saved time zone")
        check(week.setPromise(title:"散步之后读一本书",target:3) && week.weekReceipts.count>=week.life.promise!.target,"promise evaluates current week's confirmed sessions")
        date=at(28,0,0)
        check(week.weekReceipts.isEmpty && week.weeklyReview.contains("照顾生活"),"Monday midnight resets weekly statistics without penalty")
        check(week.life.promise?.target==3,"standing weekly promise persists across week boundaries")
        date=at(27,15,59);check(week.todayKey=="2026-12-27","reward date uses persisted Asia/Shanghai")

        var invalid=rich.archive;var life=invalid.life!;life.purchases.append(life.purchases[0]);invalid.life=life
        let bad=root.appendingPathComponent("invalid.json");let original=try JSONEncoder().encode(invalid);try original.write(to:bad)
        let blocked=SessionStore(file:bad)
        let preserved=try Data(contentsOf:bad)
        check(blocked.loadBlocked && preserved==original,"malformed duplicate inventory is preserved and blocked")
        var legacy=rich.archive;legacy.life=nil
        let legacyFile=root.appendingPathComponent("legacy.json");try JSONEncoder().encode(legacy).write(to:legacyFile)
        let old=SessionStore(file:legacyFile)
        check(!old.loadBlocked && old.completedCount==30 && old.life.purchases.isEmpty && old.balance==old.totalEarned,"stage5 archive remains readable with empty additive life state")
        print("All \(count) island life checks passed")
    }
}

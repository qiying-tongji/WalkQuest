import Foundation

@main struct WorldChecks {
    @MainActor static func main() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("WalkQuest-world-\(UUID())")
        defer { try? FileManager.default.removeItem(at:root) }
        var checks=0
        func check(_ condition:@autoclosure ()->Bool,_ label:String) { precondition(condition(),label);checks += 1;print("PASS: \(label)") }
        check(StoryCatalog.chapters.count==6,"six chapters imported")
        check(StoryCatalog.events.count==30 && Set(StoryCatalog.events.map(\.id)).count==30,"30 unique events")
        for (c,chapter) in StoryCatalog.chapters.enumerated() {
            check(chapter.events.count==5 && !chapter.letter.isEmpty,"chapter \(c+1) has five events and letter")
            for (i,event) in chapter.events.enumerated() {
                check(event.id==String(format:"C%02dE%02d",c+1,i+1),"canonical event ID \(event.id)")
                check(event.choices.count==2 && !event.opening.isEmpty && !event.ending.isEmpty && !event.objective.isEmpty && !event.change.isEmpty,"complete script \(event.id)")
            }
        }
        for branch in 0...1 {
            var clock=0.0
            var today=Date(timeIntervalSince1970:1_700_000_000)
            var fail=false
            let file=root.appendingPathComponent("route-\(branch).json")
            let store=SessionStore(file:file,uptime:{clock},date:{today},writer:{data,url in
                if fail { throw CocoaError(.fileWriteOutOfSpace) }
                try data.write(to:url,options:.atomic)
            })
            for (i,event) in StoryCatalog.events.enumerated() {
                if branch==1 { today=Date(timeIntervalSince1970:1_700_000_000+Double(i)*86400) }
                store.advanceIfCompleted()
                check(store.session?.eventID==event.id,"route\(branch) reaches \(event.id)")
                let kind=ActivityKind.activities[i%ActivityKind.activities.count]
                store.configure(kind:kind,easy:true,choice:branch,activityKind:kind)
                clock += 60;store.tick();check(store.session?.activeSeconds==0,"preview does not advance \(event.id)")
                store.start();clock += 3;store.tick();clock += kind.seconds(easy:true);store.tick()
                check(store.session?.phase == .awaitingConfirmation && store.completedCount==i,"goal does not unlock \(event.id)")
                if event.number==5 {
                    fail=true
                    check(store.confirm()==nil && !store.chapterFinished(event.chapterID),"failed chapter save rolls back \(event.chapterID)")
                    fail=false
                }
                let receipt=store.confirm()!
                check(receipt.eventID==event.id && receipt.choice==branch,"choice and receipt saved \(event.id)")
                check(receipt.amount==(branch==0 && i>=3 ? 0 : 30),"daily cap respected \(event.id)")
                check(store.completedCount==i+1 && store.progress(event.chapterID)==event.number,"scene reconstructed \(event.id)")
                check(store.confirm()?.id==receipt.id && store.archive.receipts.count==i+1,"repeat confirm deduplicated \(event.id)")
                let reload=SessionStore(file:file)
                check(reload.completedCount==i+1 && reload.choice(event.id)==branch,"restart preserves scene and choice \(event.id)")
                check(reload.chapterFinished(event.chapterID)==(event.number==5),"letter unlock only after node five \(event.id)")
                check(reload.chapterUnlocked(min(6,event.chapterID+1))==(event.chapterID==6 || event.number==5),"chapter prerequisite \(event.id)")
                check(reload.residents.contains("小满")==reload.completedIDs.contains("C02E05"),"Xiaoman resident gate \(event.id)")
                check(reload.residents.contains("苔苔")==reload.completedIDs.contains("C03E05"),"Taitai resident gate \(event.id)")
                check(reload.oldPhotoUnlocked==reload.completedIDs.contains("C05E03"),"old photo memory gate \(event.id)")
                check(reload.futureLetterUnlocked==reload.completedIDs.contains("C06E04"),"future letter gate \(event.id)")
                check(reload.residents.contains("眠眠")==reload.completedIDs.contains("C05E02"),"Mianmian resident gate \(event.id)")
            }
            check(store.storyComplete && store.repairCount==6 && store.completedCount==30 && store.nextEvent==nil,"route\(branch) final world complete")
            check(store.balance==(branch==0 ? 90 : 900),"route\(branch) final balance")
            store.advanceIfCompleted();check(store.session?.eventID=="C06E05" && store.archive.receipts.count==30,"no invented seventh chapter")
            let same=SessionStore(file:file)
            check(same.storyComplete && same.residents.count==4 && same.repairCount==6,"final ending survives restart")
        }
        print("All \(checks) world checks passed")
    }
}

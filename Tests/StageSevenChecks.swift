import Foundation
@main struct StageSevenChecks {
    @MainActor static func main() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let url=root.appendingPathComponent("test.json")
        var t=0.0,fail=false
        let s=SessionStore(file:url,uptime:{t},writer:{bytes,url in
            if fail {throw CocoaError(.fileWriteOutOfSpace)}
            try bytes.write(to:url,options:.atomic)
        })
        func expect(_ ok:Bool,_ name:String){precondition(ok,name);print("PASS",name)}
        expect(!s.setGoal(0) && !s.setGoal(121) && s.setGoal(1),"target bounds")
        let a=MotionItem(.arms,60),b=MotionItem(.stretch,30)
        expect(!s.applyPlan([a,a]) && !s.applyPlan([MotionItem(.arms,0)]) && s.applyPlan([a,b]),"queue validation")
        expect(s.prepareNext(),"prepare")
        s.start();t+=3;s.tick();t+=8;s.tick()
        let recovered=SessionStore(file:url)
        expect(recovered.session?.phase == .paused && recovered.session?.remaining==52,"active snapshot restores paused")
        s.pause();t+=75;s.tick()
        expect(s.session?.remaining==52 && !s.setDuration(.arms,24),"pause and edit lock")
        s.start();t+=3;s.tick();t+=52;s.tick()
        expect(SessionStore(file:url).session?.phase == .awaitingConfirmation && s.balance==0,"pending survives restart without reward")
        s.extend();s.start();t+=3;s.tick();t+=30;s.tick()
        expect(s.session?.activeSeconds==90,"extension excludes preparation")
        fail=true
        expect(s.confirm()==nil && s.itinerary.first?.id==a.id && s.balance==0,"failure rolls back queue and reward")
        fail=false
        let first=s.confirm()!
        expect(first.amount==35 && s.confirm()?.id==first.id && s.itinerary.first?.id==b.id,"retry exactly once")
        expect(s.prepareNext(),"next item")
        s.start();t+=3;s.tick();t+=7;s.tick();s.abandon()
        expect(s.itinerary.first?.id==b.id && s.todayMoving==90,"abandon retains queue and confirmed seconds")
        expect(!s.storeFurniture(.init(item:.bench,chapter:1,slot:0)) && !s.storeFurniture(.init(item:.pot,chapter:2,slot:0)),"insufficient balance and locked chapter")
        var p=DecorationPlacement(item:.pot,chapter:1,slot:0)
        expect(s.storeFurniture(p) && s.balance==5,"buy once")
        p.move(0.68,0.82);p.flipped=true
        expect(s.storeFurniture(p) && s.balance==5,"reposition free")
        let saved=SessionStore(file:url)
        expect(saved.life.placements.first?.flipped==true && saved.life.placements.first?.u==0.68,"mirror and position saved")
        expect(s.removeDecoration(.pot) && s.balance==5 && s.life.purchases.count==1,"return to inventory")
        expect(s.clearAllProgress() && SessionStore(file:url).archive.receipts.isEmpty && s.balance==0,"isolated reset")
        let bad=Data("truncated".utf8)
        try bad.write(to:url)
        let damaged=SessionStore(file:url)
        let blocked=damaged.loadBlocked && !damaged.setGoal(5)
        let preserved=try Data(contentsOf:url)
        expect(blocked && preserved==bad,"corrupt file protected")
    }
}

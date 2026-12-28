import Foundation
@main struct BayEndingChecks {
    @MainActor static func main() throws {
        var time=0.0
        let url=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:url)}
        var day=Date()
        let s=SessionStore(file:url,uptime:{ time },date:{day})
        func finish(){
            precondition(s.applyPlan([MotionItem(.arms,600)]) && s.prepareNext())
            s.start();time+=3;s.tick();time+=600;s.tick()
            let receipt=s.confirm()
            precondition(receipt != nil && s.confirm()?.id == receipt?.id)
        }
        for i in 0..<10 {
            precondition(s.completedCount==i && !s.dailyUnlocked("D04"))
            if i==9,CommandLine.arguments.count==2 {
                try Data(contentsOf:url).write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
            }
            finish();day=s.rewardCalendar.date(byAdding:.day,value:1,to:day)!
        }
        precondition(s.storyComplete && s.nextEvent==nil && s.repairCount==2 && s.residents==["阿栗","小满"])
        for id in ["D04","D01"] {
            precondition(s.dailyUnlocked(id));finish()
        }
        let restored=SessionStore(file:url)
        precondition(restored.storyComplete && restored.archive.receipts.count==12 && !restored.chapterUnlocked(3) && restored.completedCount==10)
        print("PASS 10 events, 2 residents, post-story exercise, duplicate confirmation and reload")
    }
}

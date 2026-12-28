import Foundation
// Generates a temporary debug archive with the same settlement code as the app.
// No simulator files or real activity data are read or modified.
@main struct MotionDemo {
    @MainActor static func main() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:url)}
        var elapsed=0.0
        let now=Date()
        var date=now
        let store=SessionStore(file:url,uptime:{elapsed},date:{date})
        let ending=CommandLine.arguments.contains("--ending")
        let count=ending ? 9:7
        for i in (1...count).reversed() {
            date=store.rewardCalendar.date(byAdding:.day,value:-i,to:now)!
            precondition(store.applyPlan([MotionItem(i%2==0 ? .walk:.march,600)]))
            precondition(store.prepareNext())
            store.start();elapsed+=3;store.tick();elapsed+=600;store.tick()
            precondition(store.confirm()?.isDaily==false)
        }
        date=now
        let plan=ending ? [MotionItem(.walk,540),MotionItem(.arms,24),MotionItem(.stretch,36)] :
            [MotionItem(.shoulder,120),MotionItem(.march,240),MotionItem(.stretch,120),MotionItem(.arms,120)]
        precondition(store.applyPlan(plan))
        for item in plan.dropLast(2) {
            precondition(store.prepareNext())
            store.start();elapsed+=3;store.tick();elapsed+=Double(item.seconds);store.tick()
            precondition(store.confirm()?.isDaily==true)
        }
        precondition(store.completedCount==count && store.remainingGoal==(ending ? 60:240))
        print(try Data(contentsOf:url).base64EncodedString())
    }
}

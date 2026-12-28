import Foundation
@main struct MovementChecks {
    @MainActor static func main() throws {
        let base=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:base,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:base)}
        let url=base.appendingPathComponent("motion.json")
        var clock=0.0
        var day=Date(timeIntervalSince1970:1781092800)
        let s=SessionStore(file:url,uptime:{clock},date:{day})
        func begin(_ k:ActivityKind,_ seconds:Int) {
            precondition(s.applyPlan([MotionItem(k,seconds)]) && s.prepareNext())
            s.start();clock+=3;s.tick()
            precondition(s.session?.activeSeconds==0)
        }
        @discardableResult func finish(_ sec:Double)->CompletionReceipt {
            clock+=sec;s.tick()
            let r=s.confirm()!
            precondition(r.id==s.confirm()?.id)
            return r
        }
        precondition(s.goal==10 && s.itinerary.map(\.seconds)==[120,240,120,120])
        precondition(s.setGoal(1))
        begin(.gaze,60)
        let rest=finish(60)
        precondition(rest.moving==0 && rest.amount==0 && s.completedCount==0 && s.weekDays==0)
        precondition(s.setDuration(.arms,24))
        precondition(s.arrange([.arms,.stretch],seconds:120).map(\.seconds)==[24,96])
        let plan=[MotionItem(.arms,s.duration(.arms)),MotionItem(.arms,36)]
        precondition(s.applyPlan(plan) && s.prepareNext())
        s.start();clock+=3;s.tick()
        precondition(finish(24).amount==10 && s.completedCount==0)
        precondition(s.remainingGoal==36 && s.itinerary.first?.id==plan.last?.id)
        precondition(s.prepareNext())
        s.start();clock+=3;s.tick();clock+=36;s.tick()
        precondition(s.willUnlock)
        s.selectReply(1)
        let goal=s.confirm()!
        precondition(goal.amount==25 && goal.goalAward==true && goal.choice==1 && s.weekDays==1 && s.itinerary.isEmpty)
        precondition(s.setGoal(2))
        begin(.walk,60)
        let second=finish(60)
        precondition(second.amount==5 && s.remainingGoal==0 && s.todayMoving==120 && second.isDaily)
        begin(.timed,600);precondition(finish(600).amount==50 && s.balance==90 && s.completedCount==1)
        let oldDay=s.todayKey
        day=s.rewardCalendar.date(byAdding:.day,value:1,to:day)!
        precondition(s.goal==2 && s.setGoal(5) && s.target(oldDay)==2 && s.todayMoving==0)
        begin(.walk,120);clock+=30;s.pause();clock+=60
        precondition(!s.applyPlan([]) && !s.setGoal(3) && !s.prepareNext())
        s.start();clock+=3;s.tick()
        precondition(finish(90).moving==120 && s.todayMoving==120)
        precondition(s.applyPlan(s.arrange([.march,.stretch],seconds:180)))
        let restored=SessionStore(file:url,date:{day})
        precondition(restored.itinerary.map(\.seconds)==[180] && restored.duration(.arms)==24 && restored.todayMoving==120 && restored.completedCount==1)
        precondition(s.setGoal(1))
        begin(.arms,60);precondition(finish(60).isDaily && s.completedCount==1)
        for i in 2...10 {
            day=s.rewardCalendar.date(byAdding:.day,value:1,to:day)!
            begin(.arms,60);finish(60)
            precondition(s.completedCount==i)
        }
        begin(.arms,60);finish(60)
        precondition(s.storyComplete && s.completedCount==10 && s.receipt?.isDaily==true)
        let old=base.appendingPathComponent("old.json")
        try FileManager.default.copyItem(at:URL(fileURLWithPath:"Tests/StationDemo.json"),to:old)
        let prior=SessionStore(file:old)
        precondition(!prior.loadBlocked && prior.completedCount==9 && prior.balance==90 && prior.goal==10)
        precondition(planMinutes("在宿舍，只有五分钟")==5 && planMinutes("我有12分钟")==12)
        print("PASS rest, pause, carry, ordered queue, goals, daily story, daily cap, reload, old save, ending")
    }
}

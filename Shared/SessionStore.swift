import Foundation
import Observation
#if os(iOS)
import CoreMotion
#endif

enum ActivityKind: String, Codable, CaseIterable {
    case walk, march, arms, timed, gaze, eyesRest, squat, shoulder, ankle, stretch
    var title: String { switch self { case .walk: "散步"; case .march: "原地踏步"; case .arms: "舒展抬臂"; case .timed: "自由计时";case .gaze:"远眺";case .eyesRest:"闭目休息";case .squat:"舒适蹲起";case .shoulder:"肩颈放松";case .ankle:"脚踝活动";case .stretch:"站起舒展" } }
    var symbol: String { switch self { case .walk: "figure.walk"; case .march: "shoeprints.fill"; case .arms: "figure.arms.open"; case .timed: "timer";case .gaze:"eye";case .eyesRest:"moon";case .squat:"figure.strengthtraining.functional";case .shoulder:"figure.cooldown";case .ankle:"shoeprints.fill";case .stretch:"figure.arms.open" } }
    func seconds(easy: Bool) -> Double {
        switch self { case .walk, .timed: easy ? 120 : 300; case .march: easy ? 30 : 60; case .arms: easy ? 24 : 48;case .gaze,.eyesRest,.stretch: easy ? 60 : 120;case .squat: easy ? 30 : 60;case .shoulder,.ankle: easy ? 45 : 90 }
    }
}
extension ActivityKind {
    static var activities:[ActivityKind] { allCases.filter{$0 != .timed} }
    var note:String {
        switch self {
        case .eyesRest: "先坐稳再闭目，随时可以睁眼。"
        case .squat: "按舒适幅度活动，不追求次数，随时可以暂停。"
        case .walk: "选择熟悉的路线，操作屏幕前先停稳。"
        default: "按自己的舒适节奏活动，随时可以暂停。"
        }
    }
}
enum SessionPhase: String, Codable { case preview, ready, active, paused, awaitingConfirmation, completed, abandoned }
struct ActivitySession: Codable {
    var id = UUID()
    var eventID = "C01E01"
    var choice = 0
    var activityKind: ActivityKind?
    var customSeconds: Double?
    var kind: ActivityKind = .arms
    var easy = true
    var phase: SessionPhase = .preview
    var baseProgress = 0.0
    var segmentSeconds = 24.0
    var segmentElapsed = 0.0
    var activeSeconds = 0.0
    var preparationRemaining = 3.0
    var extraRemaining = 0.0
    var direct:Bool?
    var itemID:UUID?
    var parts:[String:Double]?
    var steps:Int?
    var countSteps:Bool?
    var actual:ActivityKind {activityKind ?? kind}
    var segments:[String:Double] {parts ?? [actual.rawValue:activeSeconds]}
    var progress: Double { min(1, baseProgress + (1-baseProgress) * min(1,segmentElapsed/max(1,segmentSeconds))) }
    var remaining: Double { extraRemaining > 0 ? extraRemaining : max(0,segmentSeconds-segmentElapsed) }
}
struct CompletionReceipt: Codable, Identifiable {
    var id: UUID
    var eventID: String
    var sourceKey: String
    var confirmedAt: Date
    var rewardDay: String
    var amount: Int
    var activeSeconds: Double
    var kind: ActivityKind
    var easy: Bool
    var choice: Int
    var parts:[String:Double]?
    var steps:Int?
    var goalAward:Bool?
    var promiseAward:Bool?
    var recording: String
    var activityKind: ActivityKind?
}
struct SessionArchive: Codable {
    var schemaVersion = 1
    var rewardTimeZone = TimeZone.current.identifier
    var session: ActivitySession?
    var receipts: [CompletionReceipt] = []
    var life: IslandLife?
    var goals:[String:Int]?
    var schedule:MotionPlan?
    var durations:[String:Int]?
}

/// Single owner of the session. Uptime drives elapsed time; calendar dates only group rewards.
@MainActor @Observable
final class SessionStore {
    private(set) var archive = SessionArchive()
    var destination="岛屿"
    private(set) var dayRevision=0
    @ObservationIgnored private var displayedDay:String?
    var motionPage=0
    var footPage=0
    private(set) var errorMessage: String?
    private(set) var loadBlocked = false
    @ObservationIgnored private let file: URL
    @ObservationIgnored private let uptime: () -> Double
    @ObservationIgnored private let date: () -> Date
    @ObservationIgnored private let writer: (Data, URL) throws -> Void
    @ObservationIgnored private var anchor: Double?
    @ObservationIgnored private var lastSnapshot = 0.0
    @ObservationIgnored private var ticker: Task<Void,Never>?
    #if os(iOS)
    @ObservationIgnored private let pedometer=CMPedometer()
    @ObservationIgnored private var sampling:UUID?
    #endif
    private(set) var sensorMessage=""
    var session: ActivitySession? { archive.session }
    var receipt: CompletionReceipt? { archive.receipts.first { $0.id == session?.id } ?? archive.receipts.last }
    var completedIDs: Set<String> { Set(archive.receipts.map(\.eventID)) }
    var completedCount: Int { StoryCatalog.events.filter{completedIDs.contains($0.id)}.count }
    var currentChapter: StoryChapter { StoryCatalog.chapter(currentStory.chapterID) }
    func progress(_ chapterID:Int)->Int { StoryCatalog.chapter(chapterID).events.filter{completedIDs.contains($0.id)}.count }
    func chapterUnlocked(_ id:Int)->Bool { StoryCatalog.chapters.contains(where:{$0.id==id}) && (id==1 || progress(id-1)==5) }
    func chapterFinished(_ id:Int)->Bool { chapterUnlocked(id) && progress(id)==5 }
    var storyComplete:Bool { completedCount==StoryCatalog.events.count }
    var repairCount:Int { StoryCatalog.chapters.filter{chapterFinished($0.id)}.count }
    func choice(_ id:String)->Int { archive.receipts.first{$0.eventID==id}?.choice ?? 0 }
    func choices(_ chapterID:Int)->[Int] { StoryCatalog.chapter(chapterID).events.map{choice($0.id)} }
    var residents:[String] {
        var names=["阿栗"]
        if completedIDs.contains("C02E05") { names.append("小满") }


        return names
    }
    var oldPhotoUnlocked:Bool { completedIDs.contains("C05E03") }
    var futureLetterUnlocked:Bool { completedIDs.contains("C06E04") }
    var chapterComplete: Bool { !isDaily && chapterFinished(currentChapter.id) }
    var nextEvent: StoryEvent? { StoryCatalog.events.first{!completedIDs.contains($0.id)} }
    var currentStory: StoryEvent { StoryCatalog.event(session?.eventID ?? nextEvent?.id ?? "C02E05") }
    var flagIsBlue: Bool { archive.receipts.first{$0.eventID == "C01E03"}?.choice == 1 }
    var now:Date { date() }
    func rewardDay(_ now:Date) -> String {
        var calendar=Calendar(identifier:.gregorian);calendar.timeZone=TimeZone(identifier:archive.rewardTimeZone) ?? .current
        let c=calendar.dateComponents([.year,.month,.day],from:now)
        return String(format:"%04d-%02d-%02d",c.year!,c.month!,c.day!)
    }
    var balance: Int { totalEarned - life.spent }
    var canResume: Bool { session != nil && session?.phase != .abandoned }

    init(file: URL? = nil, uptime: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime }, date: @escaping () -> Date = Date.init,
         writer: @escaping (Data, URL) throws -> Void = { try $0.write(to:$1,options:.atomic) }) {
        let directory=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("WalkQuest")
        #if DEBUG
        let testing=ProcessInfo.processInfo.arguments.contains("--ui-testing")
        let args=ProcessInfo.processInfo.arguments
        let testName=args.contains("--station-smoke") ? "station-smoke.json" : args.contains("--light-smoke") ? "light-smoke.json" : args.contains("--journey-smoke") ? "journey-smoke.json" : args.contains("--stage3-smoke") ? "bay3-test.json" : args.contains("--bay-smoke") ? "bay-smoke.json" : args.contains("--stage6-ui-testing") ? (args.contains("--stage6-partial") ? "stage6-partial.json" : args.contains("--stage6-empty") ? "stage6-empty.json" : args.contains("--stage6-shop") ? "stage6-shop.json" : "stage6-session.json") : "ui-test-session.json"
        self.file = file ?? directory.appendingPathComponent(testing ? testName : "bay-mvp-v1.json")
        if file == nil && testing && ProcessInfo.processInfo.arguments.contains("--reset-test-session") { try? FileManager.default.removeItem(at:self.file) }
        if file == nil && testing && args.contains("--station-smoke"),
           let raw=ProcessInfo.processInfo.environment["WALKQUEST_DEMO"],
           let data=Data(base64Encoded:raw),let demo=try? JSONDecoder().decode(SessionArchive.self,from:data),!demo.receipts.isEmpty {
            try? FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
            try? data.write(to:self.file,options:.atomic)
        }
        #else
        self.file = file ?? directory.appendingPathComponent("bay-mvp-v1.json")
        #endif
        self.uptime = uptime; self.date = date; self.writer = writer
        reload()
    }
    func reload() {
        anchor = nil
        do {
            if FileManager.default.fileExists(atPath:file.path) {
                var saved = try JSONDecoder().decode(SessionArchive.self,from:Data(contentsOf:file))
                guard saved.schemaVersion == 1, TimeZone(identifier:saved.rewardTimeZone) != nil,
                      Set(saved.receipts.map(\.sourceKey)).count == saved.receipts.count,
                      (saved.life?.isValid ?? true),
                      (saved.life?.spent ?? 0)<=saved.receipts.reduce(0,{$0+$1.amount}),
                      saved.session.map({ $0.segmentSeconds > 0 && $0.segmentElapsed >= 0 && $0.baseProgress >= 0 && $0.baseProgress <= 1 && $0.activeSeconds >= 0 }) ?? true else { throw CocoaError(.fileReadCorruptFile) }
                if saved.session?.phase == .active || saved.session?.phase == .ready { saved.session?.phase = .paused }
                // Preserve old receipts and purchases, but never resume a retired quest.
                if let id=saved.session?.eventID,!StoryCatalog.events.contains(where:{$0.id==id}),DailyCatalog.option(id)==nil {saved.session=nil}
                archive = saved
            }
            loadBlocked = false; errorMessage = nil
        } catch { loadBlocked = true; errorMessage = "存档无法读取，原文件已保留。请重试读取，不会覆盖旧进度。" }
    }
    private func persist(_ value: SessionArchive) throws {
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
        try writer(encoder.encode(value),file)
    }
    @discardableResult func commit(_ value: SessionArchive) -> Bool {
        guard !loadBlocked else { return false }
        do { try persist(value); archive=value; errorMessage=nil;lastSnapshot=uptime();return true }
        catch { errorMessage="未能保存，请检查可用空间后重试。尚未显示奖励到账。";return false }
    }
    func stopTicker() { anchor=nil;ticker?.cancel();ticker=nil }
    func dismissError() { errorMessage=nil }
    func beginPreview() {
        guard !loadBlocked, !canResume, let event=nextEvent else { return }
        var next=archive;var fresh=ActivitySession();fresh.eventID=event.id;next.session=fresh;_ = commit(next)
    }
    func advanceIfCompleted() {
        guard session?.phase == .completed, let event=nextEvent else { beginPreview();return }
        var next=archive;var fresh=ActivitySession();fresh.eventID=event.id
        next.session=fresh;_ = commit(next)
    }
    func configure(kind: ActivityKind, easy: Bool, choice: Int, activityKind: ActivityKind? = nil, customSeconds: Double? = nil) {
        pause()
        guard var s=session, s.phase == .preview || s.phase == .paused else { return }
        let p=s.progress;s.parts=s.segments
        s.baseProgress=p;s.segmentElapsed=0;s.kind=kind;s.easy=easy;s.choice=choice
        s.activityKind=activityKind ?? kind
        s.customSeconds=customSeconds.map { min(1200,max(60,$0)) }
        s.segmentSeconds=max(1,ceil((1-p)*(s.customSeconds ?? kind.seconds(easy:easy))));s.phase = .preview
        var next=archive;next.session=s;_ = commit(next)
    }
    func start() {
        guard var s=session, s.phase == .preview || s.phase == .paused else { return }
        s.phase = .ready;s.preparationRemaining=3
        var next=archive;next.session=s
        if commit(next) {
            anchor=uptime();ticker?.cancel()
            ticker=Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for:.milliseconds(100))
                    guard !Task.isCancelled,let self else { break }
                    self.tick()
                    if self.session?.phase != .active && self.session?.phase != .ready { break }
                }
            }
        }
    }
    func tick() {
        guard var s=session, s.phase == .ready || s.phase == .active, let old=anchor else { return }
        let now=uptime(); let delta=max(0,now-old);anchor=now
        if s.phase == .ready {
            s.preparationRemaining=max(0,s.preparationRemaining-delta)
            if s.preparationRemaining == 0 { s.phase = .active;startSteps(s) }
            // Never count preparation or scheduler overshoot as activity.
        } else {
            let used=min(delta,s.remaining)
            var parts=s.segments
            parts[s.actual.rawValue,default:0]+=used
            s.parts=parts
            s.activeSeconds += used
            if s.extraRemaining > 0 { s.extraRemaining=max(0,s.extraRemaining-used) }
            else { s.segmentElapsed=min(s.segmentSeconds,s.segmentElapsed+used) }
            if s.remaining <= 0 { stopSteps();s.phase = .awaitingConfirmation;anchor=nil }
        }
        archive.session=s
        if now-lastSnapshot >= 5 || s.phase == .awaitingConfirmation {
            if !commit(archive) { stopSteps();archive.session?.phase = .paused;anchor=nil }
        }
    }
    func pause() {
        guard session?.phase == .active || session?.phase == .ready else { return }
        tick();stopSteps();anchor=nil;ticker?.cancel();ticker=nil
        if archive.session?.phase == .active || archive.session?.phase == .ready { archive.session?.phase = .paused }
        _ = commit(archive)
    }
    func saveForExit() { pause();if session != nil { _ = commit(archive) } }
    func retrySave() { _ = commit(archive) }
    func extend() {
        guard var s=session, s.phase == .awaitingConfirmation else { return }
        s.extraRemaining=30;s.phase = .paused
        var next=archive;next.session=s;_ = commit(next)
    }
    func abandon() {
        pause();guard session?.phase != .completed else { return }
        var next=archive;next.session=nil
        if commit(next) { anchor=nil }
    }
    @discardableResult func confirm() -> CompletionReceipt? {
        guard var s=session else { return nil }
        let seconds=s.segments.moving
        if let existing=archive.receipts.first(where:{$0.id==s.id}) {return existing}
        guard s.phase == .awaitingConfirmation else {return nil}
        let now=date();let day=rewardDay(now)
        let used=archive.receipts.filter{$0.rewardDay==day}.reduce(0){$0+$1.amount}
        let before=todayMoving
        let after=before+seconds
        let hit=before<Double(goal*60) && after>=Double(goal*60) && !todayRows.contains{$0.goalAward==true}
        if hit && !storyToday,let event=nextEvent {
            s.eventID=event.id
        } else {
            s.eventID=seconds==0 ? "D00":chapterFinished(1) ? "D06":"D05"
        }
        let key=DailyCatalog.option(s.eventID)==nil ? "main:\(s.eventID)":"free:\(s.id.uuidString)"
        let base=(seconds>0 && before==0 ? 10:0)+5*(Int(after)/60-Int(before)/60)+(hit ? 20:0)
        let r=CompletionReceipt(id:s.id,eventID:s.eventID,sourceKey:key,confirmedAt:now,rewardDay:day,amount:min(base,max(0,90-used)),activeSeconds:s.activeSeconds,kind:s.kind,easy:s.easy,choice:s.choice,parts:s.segments,steps:s.steps,goalAward:hit,promiseAward:nil,recording:s.steps != nil ? "计时＋本人确认 · 设备计步":"计时＋本人确认",activityKind:s.activityKind)
        s.phase = .completed
        var next=archive;next.session=s;next.receipts.append(r)
        // Advance only the exact item that was confirmed, in the same atomic write.
        if let plan=next.schedule,plan.date==day,let id=s.itemID,plan.items.first?.id==id {
            next.schedule=MotionPlan(date:day,start:Int(after),items:Array(plan.items.dropFirst()),ordered:true)
        }
        var updated=life
        for i in updated.plants.indices where seconds>0 && updated.plants[i].stage<3 && day>=updated.plants[i].plantedDay { updated.plants[i].activeDays.insert(day) }
        if archive.life != nil { next.life=updated }
        return commit(next) ? r : nil
    }

}

struct StoryEvent: Identifiable, Codable {
    let id: String
    let title: String
    let opening: String
    let choices: [String]
    let objective: String
    let ending: String
    let change: String
}
enum ChapterOne {
    static var events:[StoryEvent] { StoryCatalog.chapter(1).events }
    static var letter:String { StoryCatalog.chapter(1).letter }
    static func event(_ id:String)->StoryEvent { StoryCatalog.event(id) }
}

enum MotionGroup:String,CaseIterable {
    case cardio="轻量有氧",stretch="身体舒展",lower="下肢活动",rest="放松休息",free="自由活动"
}
extension ActivityKind {
    var group:MotionGroup {
        switch self {
        case .walk,.march:.cardio
        case .shoulder,.arms,.stretch:.stretch
        case .squat,.ankle:.lower
        case .eyesRest,.gaze:.rest
        case .timed:.free
        }
    }
}
extension Dictionary where Key==String,Value==Double {
    func seconds(_ group:MotionGroup)->Double {
        reduce(0){$0+(ActivityKind(rawValue:$1.key)?.group==group ? $1.value:0)}
    }
    var moving:Double {Swift.max(0,values.reduce(0,+)-seconds(.rest))}
}
extension CompletionReceipt {
    var segments:[String:Double] {parts ?? [(activityKind ?? kind).rawValue:activeSeconds]}
    var moving:Double {segments.moving}
    var breakdown:String {
        ActivityKind.allCases.compactMap { k -> String? in
            guard let time=segments[k.rawValue],time>0 else{return nil}
            return k.title+" "+durationText(time)
        }.joined(separator:" · ")
    }
}
func durationText(_ seconds:Double)->String {
    let n=Int(seconds.rounded(.down))
    if n<60 {return "\(n) 秒"}
    return "\(n/60) 分"+(n%60==0 ? "钟":" \(n%60) 秒")
}

struct MotionItem:Codable,Identifiable {
    let id:UUID
    let kind:ActivityKind
    var seconds:Int
    init(_ kind:ActivityKind,_ seconds:Int){id=UUID();self.kind=kind;self.seconds=seconds}
}
struct MotionPlan:Codable {
    let date:String
    let start:Int
    let items:[MotionItem]
    var baseline:[String:Double]?
    var ordered:Bool?
}
extension SessionStore {
    func target(_ day:String)->Int {
        let history=archive.goals ?? [:]
        guard let k=history.keys.filter({$0<=day}).max() else{return 10}
        return max(1,min(120,history[k] ?? 10))
    }
    // A day changes without requiring a new receipt or app restart.
    func refreshDay(){
        let key=rewardDay(now)
        if key != displayedDay {displayedDay=key;dayRevision+=1}
    }
    var goal:Int {target(todayKey)}
    var todayRows:[CompletionReceipt]{archive.receipts.filter{$0.rewardDay==todayKey}}
    var todayMoving:Double {todayRows.reduce(0){$0+$1.moving}}
    var remainingGoal:Int {max(0,goal*60-Int(todayMoving))}
    var fraction:Double {min(1,todayMoving/Double(goal*60))}
    var pending:Bool {canResume && session?.phase != .completed}
    var hasWork:Bool {pending && (session?.phase != .preview || (session?.activeSeconds ?? 0)>0)}
    @discardableResult func setGoal(_ n:Int)->Bool {
        guard !hasWork,(1...120).contains(n) else{return false}
        if n==goal {return true}
        var next=archive,goals=next.goals ?? [:]
        goals[todayKey]=n;next.goals=goals;next.schedule=nil
        return commit(next)
    }
    func arrange(_ kinds:[ActivityKind],seconds:Int)->[MotionItem] {
        guard !kinds.isEmpty else{return []}
        var left=max(0,min(7200,seconds)),rows=[MotionItem]()
        while left>0 {
            let kind=kinds[rows.count%kinds.count]
            let n=min(left,max(1,min(1200,duration(kind))))
            rows.append(MotionItem(kind,n))
            left-=n
        }
        return rows
    }
    private var performed:[String:Double] {
        var tally=[String:Double]()
        for r in todayRows {
            for (key,value) in r.segments where ActivityKind(rawValue:key)?.group != .rest {
                tally[key,default:0]+=value
            }
        }
        return tally
    }
    var storyToday:Bool {todayRows.contains{!$0.isDaily}}
    var storyHint:String {
        if storyComplete {return "两章故事已完成，运动仍会留下足迹。"}
        if storyToday {return "今天的故事已点亮，明天再续。"}
        if remainingGoal==0 {return "今天已达标，明天运动达标再续故事。"}
        return "每天首次运动达标，解锁一段故事。"
    }
    func duration(_ kind:ActivityKind)->Int {
        archive.durations?[kind.rawValue] ?? (kind == .march ? 240:kind.group == .rest ? 60:120)
    }
    @discardableResult func setDuration(_ kind:ActivityKind,_ seconds:Int)->Bool {
        guard !hasWork,(1...1200).contains(seconds) else{return false}
        var next=archive,defaults=archive.durations ?? [:],rows=itinerary
        defaults[kind.rawValue]=seconds;next.durations=defaults
        for i in rows.indices where rows[i].kind==kind {rows[i].seconds=seconds}
        next.schedule=MotionPlan(date:todayKey,start:Int(todayMoving),items:rows,ordered:true)
        return commit(next)
    }
    @discardableResult func applyPlan(_ items:[MotionItem])->Bool {
        guard !hasWork,items.allSatisfy({(1...1200).contains($0.seconds)}),Set(items.map(\.id)).count==items.count else{return false}
        var next=archive
        next.schedule=MotionPlan(date:todayKey,start:Int(todayMoving),items:items,ordered:true)
        return commit(next)
    }
    var itinerary:[MotionItem] {
        if let plan=archive.schedule,plan.date==todayKey,plan.ordered==true {return plan.items}
        guard remainingGoal>0 else{return []}
        let base:[ActivityKind]=[.shoulder,.march,.stretch,.arms,.walk,.ankle]
        let plan=archive.schedule.flatMap{$0.date==todayKey ? $0:nil}
        var items=plan?.items ?? []
        let start=plan?.start ?? 0
        if plan==nil {return arrange(base,seconds:remainingGoal)}
        // Recover unfinished suggestions from pre-6.8 archives once.
        var left=goal*60-start-items.reduce(0){$0+$1.seconds}
        var index=0
        while left>0 {
            let n=left<=180 ? left:left<=360 ? (left+1)/2:min(600,left/3)
            items.append(MotionItem(base[index%base.count],n))
            left-=n; index+=1
        }
        // Match like activities first. Other movement also counts, beginning
        // with the last block so a detour leaves the next suggestion intact.
        var tally=performed
        for (key,value) in plan?.baseline ?? [:] {tally[key,default:0]-=value}
        var covered=max(0,Int(todayMoving)-start)
        for i in items.indices {
            let key=items[i].kind.rawValue
            let used=min(covered,items[i].seconds,max(0,Int(tally[key] ?? 0)))
            items[i].seconds-=used;covered-=used;tally[key,default:0]-=Double(used)
        }
        for i in items.indices.reversed() {
            let used=min(covered,items[i].seconds)
            items[i].seconds-=used;covered-=used
        }
        return items.filter{$0.seconds>0}
    }
    @discardableResult func prepareNext()->Bool {
        let rows=itinerary
        guard !hasWork,!loadBlocked,let item=rows.first else{return false}
        sensorMessage=""
        var next=archive,s=ActivitySession()
        next.schedule=MotionPlan(date:todayKey,start:Int(todayMoving),items:rows,ordered:true)
        s.itemID=item.id
        s.eventID=nextEvent?.id ?? "D06"
        s.kind=item.kind;s.activityKind=item.kind;s.direct=true
        s.segmentSeconds=Double(item.seconds);s.customSeconds=s.segmentSeconds
        next.session=s
        return commit(next)
    }
    var willUnlock:Bool {
        guard let s=session,remainingGoal>0,!storyToday,!storyComplete else{return false}
        return s.segments.moving>=Double(remainingGoal)
    }
    func selectReply(_ choice:Int) {
        guard willUnlock,session?.phase == .awaitingConfirmation else{return}
        var next=archive;next.session?.choice=choice;_ = commit(next)
    }
    func requestStepAccess(){
        #if os(iOS)
        guard canCount,CMPedometer.authorizationStatus() == .notDetermined else{return}
        let now=Date()
        pedometer.queryPedometerData(from:now.addingTimeInterval(-1),to:now){_,_ in
            Task { @MainActor [weak self] in
                self?.sensorMessage=CMPedometer.authorizationStatus() == .authorized ? "设备计步已允许":"未授权计步，仍可正常计时"
            }
        }
        #endif
    }
    var canCount:Bool {
        #if os(iOS)
        return CMPedometer.isStepCountingAvailable()
        #else
        return false
        #endif
    }
    private func startSteps(_ s:ActivitySession) {
        sensorMessage=""
        #if os(iOS)
        guard s.actual == .walk,s.countSteps==true,canCount else{return}
        let status=CMPedometer.authorizationStatus()
        guard status != .denied && status != .restricted else {sensorMessage="未授权计步，仍可正常计时";return}
        let token=UUID(),before=s.steps ?? 0
        sampling=token;sensorMessage="等待设备返回步数"
        pedometer.startUpdates(from:Date()) { [weak self] data,_ in
            let count=data?.numberOfSteps.intValue
            Task { @MainActor [weak self] in
                guard let self,self.sampling==token,self.session?.phase == .active else{return}
                if let count {
                    self.archive.session?.steps=before+count
                    self.sensorMessage="设备已记录 \(before+count) 步"
                } else {self.sensorMessage="没有可用的计步数据，计时继续"}
            }
        }
        #endif
    }
    private func stopSteps(){
        #if os(iOS)
        if sampling != nil {sampling=nil;pedometer.stopUpdates()}
        #endif
    }
}
extension SessionStore {
    func setStepChoice(_ value:Bool) {
        if session?.countSteps==value || (session?.countSteps==nil && !value) {return}
        var next=archive;next.session?.countSteps=value;_ = commit(next)
    }
}
func planMinutes(_ text:String)->Int {
    let before=text.components(separatedBy:"分钟")[0]
    if text.contains("分钟") {
        let digits=String(before.reversed().prefix{$0.isNumber}.reversed())
        if let n=Int(digits) {return min(120,max(1,n))}
        let numbers=["一":1,"两":2,"二":2,"三":3,"四":4,"五":5,"六":6,"七":7,"八":8,"九":9,"十":10]
        let pair=Array(before.suffix(2))
        if pair.count==2 && pair[1]=="十" {return 10*(numbers[String(pair[0])] ?? 1)}
        if let n=numbers[String(before.suffix(1))] {return pair.first=="十" && pair.count==2 ? 10+n:n}
    }
    return 5
}

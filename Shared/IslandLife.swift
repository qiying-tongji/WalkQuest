import Foundation

enum DecorationItem:String,Codable,CaseIterable,Identifiable {
    case pot,chime,bench,flowerbed,sign,lamp,poster,rug,basket,starMat
    var id:String { rawValue }
    var title:String { switch self {case .pot:"花盆";case .chime:"风铃";case .bench:"长椅";case .flowerbed:"花坛";case .sign:"门牌";case .lamp:"路灯";case .poster:"海报";case .rug:"地毯";case .basket:"野餐篮";case .starMat:"观星垫"} }
    var price:Int { switch self {case .pot,.poster:30;case .chime,.sign:40;case .bench,.lamp,.basket:60;case .flowerbed,.rug,.starMat:80} }
    var index:Int { Self.allCases.firstIndex(of:self)! }
}
struct DecorationPurchase:Codable,Identifiable { var id=UUID();var item:DecorationItem;var paid:Int;var date:Date }
struct DecorationPlacement:Codable,Equatable { var item:DecorationItem;var chapter:Int;var slot:Int
    var x:Double?;var y:Double?;var zoom:Double?;var flipped:Bool?
    var u:Double { x ?? (0.15+Double(slot%3)*0.30) }
    var v:Double { y ?? (1.2/1.34) }
    var size:Double { zoom ?? 1 }
    var valid:Bool { ((0..<3).contains(slot) || slot==3+item.index) && (0...1).contains(u) && (0...1).contains(v) && (0.55...1.65).contains(size) }
    mutating func move(_ a:Double,_ b:Double) {
        let pad = 0.1*size
        x=min(1-pad,max(pad,a)); y=min(0.95-pad*0.45,max(0.13+pad*0.45,b))
    }
}
enum FlowerSpecies:String,Codable,CaseIterable,Identifiable {
    case daisy,sunflower
    var id:String { rawValue }
    var title:String { self == .daisy ? "雏菊" : "向日葵" }
    var column:Int { self == .daisy ? 0 : 1 }
}
struct GardenPlant:Codable,Identifiable {
    var id:Int
    var species:FlowerSpecies
    var plantedDay:String
    var activeDays:Set<String>=[]
    var stage:Int { min(3,activeDays.count) }
    var stageTitle:String { ["种子","幼苗","新叶","开花"][stage] }
}
struct PersonalPromise:Codable {
    var title:String
    var target:Int
}
struct IslandPreferences:Codable {
    var islandName="微光岛"
    var reduceMotion=false
}
struct IslandLife:Codable {
    var purchases:[DecorationPurchase]=[]
    var placements:[DecorationPlacement]=[]
    var plants:[GardenPlant]=[]
    var promise:PersonalPromise?
    var preferences=IslandPreferences()
    var spent:Int { purchases.reduce(0){$0+$1.paid} }
    var isValid:Bool {
        Set(purchases.map(\.item)).count==purchases.count && purchases.allSatisfy{$0.paid==$0.item.price} &&
        Set(placements.map(\.item)).count==placements.count && Set(placements.map{"\($0.chapter):\($0.slot)"}).count==placements.count &&
        placements.allSatisfy{p in (1...6).contains(p.chapter) && p.valid && purchases.contains{$0.item==p.item}} &&
        plants.count<=2 && Set(plants.map(\.id)).count==plants.count && plants.allSatisfy{(0..<2).contains($0.id) && $0.activeDays.count<=3} &&
        (promise.map{(1...14).contains($0.target) && !$0.title.isEmpty && $0.title.count<=60} ?? true) &&
        (1...12).contains(preferences.islandName.count)
    }
}
struct DailyOption:Identifiable {
    let id:String
    let title:String
    let chapter:Int
    let opening:String
    let ending:String
    var event:StoryEvent { StoryEvent(id:id,title:title,opening:opening,choices:["一起慢慢来。","给自己留一点空隙。"],objective:"给自己一段轻松的活动时间",ending:ending,change:"这一次日常已记录；不会增加主线碎片。") }
}
enum DailyCatalog {
    static let items=[
        DailyOption(id:"D01",title:"灯塔巡看",chapter:1,opening:"阿栗：陪我看看海？",ending:"阿栗：今天的灯也在。"),
        DailyOption(id:"D04",title:"站台散步",chapter:2,opening:"小满：陪我去站台收今天的信吧。",ending:"信件已经分好。长椅上，给你留了个位置。")]
    private static let archived=[
        DailyOption(id:"D02",title:"花园小憩",chapter:3,opening:"苔苔：去看看新叶吧。",ending:"苔苔：慢慢长也很好。"),
        DailyOption(id:"D03",title:"邮局整理",chapter:4,opening:"小满：替今天盖枚邮戳？",ending:"小满：这一点日常也留下了。")]
    static func option(_ id:String)->DailyOption? { (items+archived+[
        DailyOption(id:"D05",title:"海湾运动",chapter:1,opening:"",ending:"今天又向灯塔走近了一点。"),
        DailyOption(id:"D06",title:"海湾运动",chapter:2,opening:"",ending:"海风记住了今天的脚步。"),
        DailyOption(id:"D00",title:"放松一会儿",chapter:1,opening:"休息一下。",ending:"谢谢你给自己留了一点安静的时间。")]).first{$0.id==id} }
}
extension CompletionReceipt {
    var isDaily:Bool { sourceKey.hasPrefix("free:") }
}
extension SessionStore {
    var life:IslandLife { archive.life ?? IslandLife() }
    var isDaily:Bool { DailyCatalog.option(session?.eventID ?? "") != nil }
    var gardeningUnlocked:Bool { chapterFinished(3) }
    var totalEarned:Int { archive.receipts.reduce(0){$0+$1.amount} }
    var todayKey:String { _=dayRevision;return rewardDay(now) }
    var rewardCalendar:Calendar {
        var c=Calendar(identifier:.gregorian);c.timeZone=TimeZone(identifier:archive.rewardTimeZone) ?? .current;c.firstWeekday=2;c.minimumDaysInFirstWeek=4;return c
    }
    var weekInterval:DateInterval { rewardCalendar.dateInterval(of:.weekOfYear,for:now)! }
    var weekReceipts:[CompletionReceipt] { archive.receipts.filter{$0.moving>0 && $0.confirmedAt>=weekInterval.start && $0.confirmedAt<weekInterval.end} }
    var weekDays:Int { Set(weekReceipts.map(\.rewardDay)).count }
    var weeklyReview:String {
        weekReceipts.isEmpty ? "这一周也可以先照顾生活，小岛一直都在。" : "这一周，你留下了\(weekReceipts.count)次小小行动，在\(weekDays)天给自己留了一点活动时间。你的小岛已有\(repairCount)处亮起。下次，我们仍从一点点开始。"
    }
    func dailyUnlocked(_ id:String)->Bool { DailyCatalog.items.first(where:{$0.id==id}).map{chapterFinished($0.chapter)} ?? false }
    var dailyRewardRemaining:Int { max(0,3-archive.receipts.filter{$0.isDaily && $0.rewardDay==todayKey}.count) }
    var suggestedDaily:DailyOption? { let unlocked=DailyCatalog.items.filter{dailyUnlocked($0.id)};return unlocked.isEmpty ? nil : unlocked[(rewardCalendar.ordinality(of:.day,in:.year,for:now) ?? 1)%unlocked.count] }
    @discardableResult func beginDaily(_ id:String)->Bool {
        guard dailyUnlocked(id),session == nil || session?.phase == .completed || session?.phase == .abandoned else { return false }
        var candidate=archive;var fresh=ActivitySession();fresh.eventID=id;candidate.session=fresh;return commit(candidate)
    }
    func storeFurniture(_ p:DecorationPlacement)->Bool {
        guard chapterUnlocked(p.chapter),p.valid else { return false }
        var next=archive, updated=life
        if !updated.purchases.contains(where:{$0.item==p.item}) {
            guard balance >= p.item.price else { return false }
            updated.purchases.append(.init(item:p.item,paid:p.item.price,date:now))
        }
        updated.placements.removeAll{$0.item==p.item}
        var saved=p; saved.slot=3+p.item.index
        updated.placements.append(saved)
        next.life=updated
        return updated.isValid && commit(next)
    }
    @discardableResult func purchaseAndPlace(_ item:DecorationItem,chapter:Int,slot:Int)->Bool {
        guard chapterUnlocked(chapter),(0..<3).contains(slot) else { return false }
        var candidate=archive;var updated=life
        if !updated.purchases.contains(where:{$0.item==item}) {
            guard balance>=item.price else { return false }
            updated.purchases.append(DecorationPurchase(item:item,paid:item.price,date:now))
        }
        updated.placements.removeAll{$0.item==item || ($0.chapter==chapter && $0.slot==slot)}
        updated.placements.append(DecorationPlacement(item:item,chapter:chapter,slot:slot))
        candidate.life=updated;return commit(candidate)
    }
    @discardableResult func removeDecoration(_ item:DecorationItem)->Bool {
        var candidate=archive;var updated=life;updated.placements.removeAll{$0.item==item};candidate.life=updated;return commit(candidate)
    }
    @discardableResult func sow(_ species:FlowerSpecies,slot:Int)->Bool {
        guard gardeningUnlocked,(0..<2).contains(slot),life.plants.first(where:{$0.id==slot}).map({$0.stage==3}) ?? true else { return false }
        var candidate=archive;var updated=life
        var plant=GardenPlant(id:slot,species:species,plantedDay:todayKey)
        if archive.receipts.contains(where:{$0.rewardDay==todayKey}) { plant.activeDays.insert(todayKey) }
        updated.plants.removeAll{$0.id==slot};updated.plants.append(plant);candidate.life=updated;return commit(candidate)
    }
    @discardableResult func setPromise(title:String,target:Int)->Bool {
        let text=String(title.trimmingCharacters(in:.whitespacesAndNewlines).prefix(60));guard !text.isEmpty,(1...14).contains(target) else { return false }
        var candidate=archive;var updated=life;updated.promise=PersonalPromise(title:text,target:target);candidate.life=updated;return commit(candidate)
    }
    @discardableResult func cancelPromise()->Bool { var candidate=archive;var updated=life;updated.promise=nil;candidate.life=updated;return commit(candidate) }
    @discardableResult func setPreferences(name:String,reduceMotion:Bool)->Bool {
        let text=String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(12));guard !text.isEmpty else { return false }
        var candidate=archive;var updated=life;updated.preferences.islandName=text;updated.preferences.reduceMotion=reduceMotion;candidate.life=updated;return commit(candidate)
    }
    @discardableResult func clearAllProgress()->Bool { pause();let success=commit(SessionArchive());if success { stopTicker() };return success }
}

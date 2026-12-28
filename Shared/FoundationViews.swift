import SwiftUI

private let forest = Color(red: 0.26, green: 0.36, blue: 0.24)
private let cream = Color(red: 1, green: 0.97, blue: 0.91)

struct DiagnosticsHome: View {
    @Environment(EnvironmentStore.self) private var store
    #if os(visionOS)
    @Environment(\.openWindow) private var openWindow
    #endif

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Label("WalkQuest", systemImage: "sun.horizon.fill")
                        .font(.headline)
                    Spacer()
                    Text("阶段 0 · 环境验证").font(.caption)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "sparkles").font(.system(size: 42)).foregroundStyle(.orange)
                    Text("微光漫游").font(.largeTitle.bold())
                    Text("从一点点光开始。")
                        .font(.title3)
                    Text("基础工程已启动。这里用于检查导航、共享状态和窗口生命周期。")
                        .foregroundStyle(.secondary)
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 24))

                VStack(alignment: .leading, spacing: 14) {
                    Label("开发环境已连接", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                    Text(platformDescription).accessibilityIdentifier("platformLabel")
                    Text("共享测试值：\(store.testValue)")
                        .monospacedDigit()
                        .accessibilityIdentifier("sharedValue")
                    Button("测试值 +1") { store.testValue += 1 }
                        .accessibilityIdentifier("incrementValue")
                        .buttonStyle(.bordered)
                    #if os(visionOS)
                    Text(store.practiceVisible ? "跟练窗口：已打开" : "跟练窗口：已关闭")
                        .accessibilityIdentifier("practiceStatus")
                    Text("窗口关闭次数：\(store.practiceCloseCount)")
                        .accessibilityIdentifier("closeCount")
                    #endif
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 24))
                Text("本页没有运动计时、奖励或存档功能；视觉成品将在阶段 1 制作。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("岛屿")
        .tint(forest)
        #if os(iOS)
        .background(cream)
        #endif
    }

    private var platformDescription: String {
        #if os(visionOS)
        "原生 visionOS · 共享 Swift 代码"
        #else
        "原生 iOS · 共享 Swift 代码"
        #endif
    }
}

struct FoundationPlaceholder: View {
    let title: String
    let symbol: String
    var body: some View {
        ContentUnavailableView(title, systemImage: symbol,
                               description: Text("导航已接通，内容将在后续阶段实现。"))
            .navigationTitle(title)
    }
}

private enum Palette {
    static let ink = Color(red: 0.20, green: 0.29, blue: 0.21)
    static let gold = Color(red: 0.69, green: 0.45, blue: 0.15)
}

struct GreenButton: View {
    let title: String
    var action: () -> Void
    var body: some View {
        Button(action:action) {
            HStack { Spacer();Text(title).font(.headline);Image(systemName:"arrow.right");Spacer() }
                .padding(.vertical,16).foregroundStyle(.white)
                .background(forest,in:Capsule())
        }.buttonStyle(.plain)
    }
}

private extension View {
    @ViewBuilder func inlineTitle() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

private let bayInk=Color(red:0.12,green:0.32,blue:0.26)
private let pageColor=Color(red:1,green:0.977,blue:0.91)

private struct JournalPage<Content:View>:View {
    let name:String
    let shortcut:String
    let icon:String
    let identifier:String
    let open:()->Void
    @ViewBuilder let content:()->Content
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                HStack {
                    Text(name).font(.system(.largeTitle,design:.serif,weight:.bold))
                    Spacer()
                    Button(action:open) {
                        Label(shortcut,systemImage:icon).font(.subheadline.bold())
                            .padding(.horizontal,14).frame(minHeight:42).background(bayInk.opacity(0.07),in:Capsule())
                    }.accessibilityIdentifier(identifier)
                }
                content()
            }.padding(20).frame(maxWidth:620).frame(maxWidth:.infinity)
        }.buttonStyle(.plain).foregroundStyle(bayInk).tint(bayInk)
            .background(pageColor.ignoresSafeArea())
            #if os(iOS)
            .toolbar(.hidden,for:.navigationBar)
            #endif
    }
}
private struct BaySheet<Content:View>:View {
    @Environment(\.dismiss) private var dismiss
    let title:String
    @ViewBuilder let content:()->Content
    var body:some View {
        NavigationStack {
            ScrollView {
                content().padding(20).frame(maxWidth:620).frame(maxWidth:.infinity)
            }.background(pageColor.ignoresSafeArea()).foregroundStyle(bayInk).navigationTitle(title)
                .toolbar { ToolbarItem(placement:.confirmationAction) {
                    Button("完成"){dismiss()}.accessibilityIdentifier("closeStoryReview")
                } }
        }.tint(bayInk)
    }
}
private struct StoryCover:View {
    @Environment(SessionStore.self) private var store
    let id:Int
    let title:String
    let caption:String
    var body:some View {
        LifeScene(chapter:id,stage:store.progress(id),choices:store.choices(id))
            .frame(height:162)
            .overlay(LinearGradient(colors:[.clear,.black.opacity(0.72)],startPoint:.center,endPoint:.bottom))
            .overlay(alignment:.bottomLeading) {
                VStack(alignment:.leading,spacing:4) {
                    Text(caption).font(.caption.bold())
                    Text(title).font(.system(.title2,design:.serif,weight:.bold))
                }.foregroundStyle(.white).padding(16)
            }.clipShape(RoundedRectangle(cornerRadius:18)).contentShape(Rectangle())
            .accessibilityElement(children:.ignore).accessibilityLabel(title+"，"+caption)
    }
}
struct AdventureMap: View {
    @Environment(SessionStore.self) private var store
    #if os(visionOS)
    @Environment(\.openWindow) private var openWindow
    #endif
    @State private var goals=false
    private func workout(){
        if store.prepareNext() {flow=true}
    }
    @State private var chosen:Int?
    @State private var directory=false
    @State private var future=0
    @State private var flow=false
    @State private var review:CompletionReceipt?
    private var current:Int {store.nextEvent?.chapterID ?? 2}
    private var chapter:StoryChapter {StoryCatalog.chapter(chosen ?? current)}
    private func resume(){
        #if os(visionOS)
        if store.session?.phase != .preview {openWindow(id:"practice",value:"current");return}
        #endif
        flow=true
    }
    var body:some View {
        JournalPage(name:"运动",shortcut:"目标 \(store.goal) 分钟",icon:"target",identifier:"goalEditor",open:{goals=true}) {
            Picker("运动分类",selection:Binding(get:{store.motionPage},set:{store.motionPage=$0})) {
                Text("今日计划").tag(0);Text("运动库").tag(1);Text("旅程").tag(2)
            }.pickerStyle(.segmented)
            if store.motionPage==0 {
                DailyPlanView(begin:workout,resume:resume,review:{review=$0})
            } else if store.motionPage==1 {
                MotionLibrary()
            } else {
            HStack {
                Button("全部章节",systemImage:"list.bullet"){directory=true}.accessibilityIdentifier("chapterList")
                Spacer()
            }
            Text(store.storyHint).font(.footnote)
            story
            }
        }.sheet(isPresented:$goals){GoalEditor(minutes:store.goal)}
        .sheet(isPresented:$directory) { chapterMenu }
        .sheet(isPresented:$flow,onDismiss:{chosen=nil}) { AdventurePrototype() }
        .sheet(item:$review) { r in BaySheet(title:r.isDaily ? "活动记录":"故事回看"){ReceiptDetail(receipt:r)} }
        .onChange(of:store.completedCount) {chosen=nil}
    }
    @ViewBuilder private var story:some View {
        StoryCover(id:chapter.id,title:chapter.title,caption:"第\(chapter.id==1 ? "一":"二")章  /  \(chapter.place)")
        VStack(spacing:0) {
            HStack {
                Text(store.chapterFinished(chapter.id) ? "已完成的故事":"这段旅程").font(.headline)
                Spacer(); Text("\(store.progress(chapter.id)) / 5").monospacedDigit().font(.subheadline)
            }.padding(.bottom,5)
            ForEach(chapter.events) { event in
                let receipt=store.archive.receipts.first{$0.eventID==event.id}
                let next=store.nextEvent?.id==event.id
                Button {
                    if let receipt {review=receipt} else {store.motionPage=0}
                } label:{
                    HStack(spacing:12) {
                        Group {
                            if next {Text("\(event.number)").foregroundStyle(.white)}
                            else {Image(systemName:receipt==nil ? "lock":"checkmark")}
                        }.font(.caption.bold()).frame(width:28,height:28)
                            .background(next ? Palette.gold:bayInk.opacity(0.08),in:Circle())
                        Text(event.title).font(.body.weight(next ? .semibold:.regular)).multilineTextAlignment(.leading)
                        Spacer()
                        Text(next ? (store.storyToday ? "明日再续":"去计划"):receipt==nil ? "未开启":"回看").font(.caption)
                    }.foregroundStyle(next ? Color(red:0.56,green:0.30,blue:0.10):receipt==nil ? Color.secondary:bayInk)
                        .frame(minHeight:50).contentShape(Rectangle())
                }.disabled(receipt==nil && !next).accessibilityIdentifier("event-\(event.id)")
                Divider()
            }
        }
        if chapter.id != current {
            GreenButton(title:"回到当前章节"){chosen=nil}
        } else {
            GreenButton(title:"查看今日计划"){store.motionPage=0}.accessibilityIdentifier("continueStory")
        }
    }
    private var chapterMenu:some View {
        BaySheet(title:"全部章节") {
            VStack(spacing:0) {
                ForEach(1...4,id:\.self) { n in
                    let unlocked=store.chapterUnlocked(n)
                    Button {
                        if n>2 {future=n}
                        else {chosen=n;directory=false}
                    } label:{
                        HStack {
                            Text("0\(n)").font(.subheadline.monospacedDigit()).foregroundStyle(Palette.gold)
                            Text(n>2 ? (n==3 ? "第三章":"第四章"):StoryCatalog.chapter(n).title).font(.headline)
                            Spacer()
                            Text(unlocked ? (store.chapterFinished(n) ? "已完成":"进行中") + " · \(store.progress(n))/5":n==2 ? "完成第一章":"未解锁").font(.caption)
                            Image(systemName:unlocked ? "chevron.right":"lock")
                        }.frame(minHeight:63).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(!unlocked && n==2).accessibilityIdentifier("chapter-\(n)")
                    Divider()
                }
            }.alert("未解锁",isPresented:Binding(get:{future>0},set:{if !$0 {future=0}})) {Button("知道了",role:.cancel){}} message:{Text(futureMessage)}
        }.presentationDetents([.medium,.large])
    }
}
private enum Shelf:String,Identifiable,CaseIterable {
    case letters="来信",tickets="纪念票",wallpapers="壁纸",cards="纪念卡"
    var id:String {rawValue}
    var icon:String {
        switch self {case .letters:"envelope";case .tickets:"ticket";case .wallpapers:"photo";case .cards:"rectangle.stack"}
    }
}

private struct ActivityIndex {
    let month:Date
    let days:[Date]
    let offset:Int
    let records:[CompletionReceipt]
    let grouped:[String:[CompletionReceipt]]
    init(calendar:Calendar,date:Date,receipts:[CompletionReceipt]){
        let interval=calendar.dateInterval(of:.month,for:date)!
        month=interval.start
        offset=(calendar.component(.weekday,from:interval.start)-calendar.firstWeekday+7)%7
        days=(0..<calendar.range(of:.day,in:.month,for:date)!.count).compactMap{calendar.date(byAdding:.day,value:$0,to:interval.start)}
        records=receipts.filter{$0.confirmedAt>=interval.start && $0.confirmedAt<interval.end}.sorted{$0.confirmedAt>$1.confirmedAt}
        grouped=Dictionary(grouping:records,by:\.rewardDay)
    }
}
struct FootprintsView: View {
    @Environment(SessionStore.self) private var store

    @State private var book=false
    @State private var weekly=false
    @State private var wholeMonth=false
    @State private var selected:Date?
    @State private var shelf:Shelf?
    @State private var showDate=false
    @State private var review:CompletionReceipt?
    @State private var friend:Int?
    private var cal:Calendar {store.rewardCalendar}
    private var date:Date {selected ?? store.now}
    private var receipts:[CompletionReceipt] {store.archive.receipts}
    private var monthTitle:String {"\(cal.component(.year,from:date).description) 年 \(cal.component(.month,from:date)) 月"}
    private var completed:[StoryChapter] {StoryCatalog.chapters.filter{store.chapterFinished($0.id)}}
    private var ticket:Bool {store.completedIDs.contains("C02E02")}
    private func shift(_ n:Int){
        let first=cal.dateInterval(of:.month,for:date)!.start
        guard let next=cal.date(byAdding:.month,value:n,to:first),let limit=cal.dateInterval(of:.month,for:next) else{return}
        if cal.isDate(next,equalTo:store.now,toGranularity:.month) {selected=nil}
        else {selected=receipts.filter{$0.confirmedAt>=next && $0.confirmedAt<limit.end}.map(\.confirmedAt).max() ?? next}
    }
    var body:some View {
        JournalPage(name:"足迹",shortcut:"纪念册",icon:"book.closed",identifier:"openMemoryBook",open:{book=true}) {
            Picker("足迹分类",selection:Binding(get:{store.footPage},set:{store.footPage=$0})) {
                Text("运动统计").tag(0);Text("活动日历").tag(1);Text("收藏").tag(2)
            }.pickerStyle(.segmented)
            if store.footPage==0 { MotionStats(openDay:{selected=$0;store.footPage=1},weekly:{weekly=true}) }
            else if store.footPage==2 {collection}
            else {calendar(ActivityIndex(calendar:cal,date:date,receipts:receipts))}
        }.accessibilityIdentifier("footprintsScroll")
            .sheet(isPresented:$book){MemoryBookView()}
            .sheet(isPresented:$weekly){BaySheet(title:"本周回顾"){WeeklyLifeView()}}
            .sheet(item:$review) {r in BaySheet(title:"回看与纪念卡"){ReceiptDetail(receipt:r)}}
            .sheet(item:$shelf) { section in
                Keepsakes(section:section)
            }
            .sheet(isPresented:$wholeMonth) {
                let data=ActivityIndex(calendar:cal,date:date,receipts:receipts)
                RecordList(title:monthTitle,receipts:data.records)
            }
            .sheet(isPresented:$showDate) {
                BaySheet(title:"跳到日期"){
                    VStack(spacing:18) {
                        DatePicker("选择日期",selection:Binding(get:{date},set:{selected=$0}),in:...store.now,displayedComponents:.date)
                            .datePickerStyle(.graphical).environment(\.calendar,cal).environment(\.timeZone,cal.timeZone)
                        GreenButton(title:"回到今天"){selected=nil;showDate=false}
                    }
                }
            }
    }
    @ViewBuilder private func calendar(_ data:ActivityIndex)->some View {
        VStack(spacing:6) {
            HStack {
                Button {shift(-1)} label:{Image(systemName:"chevron.left").frame(width:44,height:44)}.accessibilityLabel("上个月").accessibilityIdentifier("previousMonth")
                Spacer()
                Button {showDate=true} label:{
                    HStack {Text(monthTitle).font(.system(.headline,design:.serif));Image(systemName:"chevron.down").font(.caption)}.frame(minHeight:44)
                }.accessibilityIdentifier("pickMonth")
                Spacer()
                Button {shift(1)} label:{Image(systemName:"chevron.right").frame(width:44,height:44)}.accessibilityLabel("下个月").accessibilityIdentifier("nextMonth")
                    .disabled(cal.isDate(date,equalTo:store.now,toGranularity:.month))
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:1),count:7),spacing:3) {
                ForEach(["一","二","三","四","五","六","日"],id:\.self){Text($0).font(.caption).foregroundStyle(.secondary)}
                ForEach(0..<data.offset,id:\.self){_ in Color.clear.frame(height:36)}
                ForEach(data.days,id:\.self){ d in
                    let key=store.rewardDay(d)
                    let items=data.grouped[key] ?? []
                    let count=items.count
                    let total=items.reduce(0){$0+$1.moving}
                    let met=total>=Double(store.target(key)*60)
                    let chosen=cal.isDate(d,inSameDayAs:date)
                    Button {selected=d} label:{
                        Text("\(cal.component(.day,from:d))").font(.subheadline.monospacedDigit())
                            .frame(width:35,height:35)
                            .foregroundStyle(met ? Color.white:bayInk)
                            .background(met ? bayInk:total>0 ? Color(red:0.85,green:0.91,blue:0.77):Color.clear,in:Circle())
                            .overlay{if chosen { Circle().stroke(Palette.gold,lineWidth:2) } else if count>0 && total==0 { Circle().stroke(style:StrokeStyle(lineWidth:1,dash:[3,3])) }}
                            .frame(maxWidth:.infinity,minHeight:37).contentShape(Rectangle())
                    }.disabled(d>store.now).accessibilityLabel("\(key)，\(count)次活动")
                        .accessibilityIdentifier("day-\(key)")
                }
            }
        }
        Text("浅绿 · 有运动　深绿 · 达标　虚线 · 仅放松　金圈 · 选中").font(.caption2)
        Button {weekly=true} label:{
            HStack {
                Label("本周回顾",systemImage:"leaf");Spacer()
                Text("\(store.weekDays) 天").font(.caption);Image(systemName:"chevron.right").font(.caption)
            }.padding(13).background(Palette.gold.opacity(0.1),in:RoundedRectangle(cornerRadius:14))
        }.accessibilityIdentifier("openWeeklyReview")
        let today=data.grouped[store.rewardDay(date)] ?? []
        VStack(spacing:4) {
            HStack {
                Text("\(cal.component(.month,from:date)) 月 \(cal.component(.day,from:date)) 日").font(.headline)
                Spacer()
                if !data.records.isEmpty {
                    Button {wholeMonth=true} label:{
                        HStack(spacing:5){ Text("本月全部 · \(data.records.count) 次");Image(systemName:"chevron.right") }.font(.caption.bold()).frame(minHeight:38)
                    }.accessibilityIdentifier("allMonth")
                }
            }
            Text("运动 "+durationText(today.reduce(0){$0+$1.moving})+" / \(store.target(store.rewardDay(date))) 分钟").font(.subheadline).frame(maxWidth:.infinity,alignment:.leading)
            if today.isEmpty {
                Text(receipts.isEmpty ? "完成活动后点「我完成了」，这里就会留下第一条记录。":"这一天没有记录。点浅绿色的日期，看看那天的故事。")
                    .font(.subheadline).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,8)
            }
            LazyVStack(spacing:3){ForEach(today){ r in ActivityRow(r:r){review=r} }}
        }
    }
    private func subtitle(_ section:Shelf)->String {
        switch section {
        case .tickets:ticket ? "海湾站台票":"还没收到"
        case .letters:completed.isEmpty ? "完成章节后收到":"\(completed.count) 封来信"
        case .wallpapers:"\(completed.count) 张 · 修复纪念"
        case .cards:"\(receipts.count) 张 · 按章节"
        }
    }
    @ViewBuilder private var collection:some View {
        Text("岛上寄来的").font(.headline)
        LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:12) {
            ForEach(Shelf.allCases) { section in
                Button {shelf=section} label:{
                    VStack(alignment:.leading,spacing:7) {
                        Image(systemName:section.icon).font(.title2).frame(height:27).padding(.bottom,6)
                        Text(section.rawValue).font(.headline)
                        Text(subtitle(section)).font(.caption).foregroundStyle(.secondary)
                    }.padding(15).frame(maxWidth:.infinity,alignment:.leading)
                        .background(Palette.gold.opacity(0.10),in:RoundedRectangle(cornerRadius:16))
                }.accessibilityIdentifier("shelf-\(section.icon)")
            }
        }
        Text("遇见的朋友").font(.headline).padding(.top,6)
        ForEach(StoryCatalog.chapters.filter{store.chapterUnlocked($0.id)}) { chapter in
            Button {friend=friend==chapter.id ? nil:chapter.id} label:{
                HStack(spacing:14) {
                    Image(chapter.id==1 ? "Ali":"Xiaoman").resizable().scaledToFit().frame(width:60,height:60)
                    Text(chapter.role).font(.headline);Spacer();Text(chapter.place).font(.subheadline)
                    Image(systemName:friend==chapter.id ? "chevron.up":"chevron.down").font(.caption)
                }.contentShape(Rectangle())
            }
            if friend==chapter.id {
                Text(chapter.id==1 ? "守着灯塔的小狐狸。阿栗一直在等一个能陪他读信的人。":store.storyComplete ? "小满留在岛上当了邮差。下次见面，一起去站台收信吧。":"戴蓝帽子的小兔子。小满和你正在修复海湾站。").font(.subheadline)
            }
            Divider()
        }
    }
}

private struct ActivityRow:View {
    let r:CompletionReceipt
    let action:()->Void
    var body:some View {
        let event=StoryCatalog.event(r.eventID)
        Button(action:action) {
            HStack(spacing:12) {
                Image(StoryCatalog.chapter(event.chapterID).asset).resizable().scaledToFill()
                    .frame(width:54,height:42).clipShape(RoundedRectangle(cornerRadius:9))
                VStack(alignment:.leading,spacing:4) {
                    Text(r.breakdown).font(.headline)
                    Text("\(event.title) · \(r.amount) 微光"+(r.steps.map{" · \($0) 步"} ?? "")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer();Image(systemName:"chevron.right").font(.caption)
            }.padding(.vertical,8).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier(r.isDaily ? "receipt-\(r.id.uuidString)":"receipt-\(r.eventID)")
        Divider()
    }
}

private struct RecordList:View {
    let title:String
    let receipts:[CompletionReceipt]
    @State private var review:CompletionReceipt?
    var body:some View {
        BaySheet(title:title) {
            LazyVStack(alignment:.leading,spacing:3) {
                ForEach(receipts) { r in
                    Text(r.rewardDay).font(.caption).foregroundStyle(.secondary)
                    ActivityRow(r:r){review=r}
                }
            }.sheet(item:$review){r in BaySheet(title:"回看与纪念卡"){ReceiptDetail(receipt:r)}}
        }
    }
}

private struct Keepsakes:View {
    @Environment(SessionStore.self) private var store
    let section:Shelf
    @State private var wallpaper:CompletionReceipt?
    @State private var review:CompletionReceipt?
    private var finished:[StoryChapter] { StoryCatalog.chapters.filter{store.chapterFinished($0.id)} }
    private var chapters:[StoryChapter] {
        let ids=Set(store.archive.receipts.map{StoryCatalog.event($0.eventID).chapterID})
        return ids.sorted().map{StoryCatalog.chapter($0)}
    }
    var body:some View {
        BaySheet(title:section.rawValue) {
            LazyVStack(alignment:.leading,spacing:18) {
                switch section {
                case .letters:
                    if finished.isEmpty {Text("完成第一章后，阿栗的来信会留在这里。")}
                    ForEach(finished) { ch in
                        DisclosureGroup("第\(ch.id)章 · \(ch.role)的来信"){
                            FirstLetter(text:ch.letter,heading:ch.role+"的来信").padding(.top,10)
                        }
                    }
                case .tickets:
                    if store.completedIDs.contains("C02E02") {StationTicket()}
                    else {Text("在第二章收齐散落的车票，就能收到海湾站台票。")}
                case .wallpapers:
                    if finished.isEmpty {Text("修好灯塔后，可以在这里保存第一张壁纸。")}
                    ForEach(finished) { ch in
                        Button {wallpaper=store.archive.receipts.first{$0.eventID==ch.events.last?.id}} label:{
                            StoryCover(id:ch.id,title:ch.place+"壁纸",caption:"预览与导出  ·  PNG")
                        }.contentShape(Rectangle()).buttonStyle(.plain).accessibilityIdentifier("wallpaper-\(ch.id)")
                    }
                case .cards:
                    if store.archive.receipts.isEmpty {Text("每次确认完成活动后，都能在这里制作一张纪念卡。")}
                    ForEach(chapters) {ch in
                        let rows=store.archive.receipts.filter{StoryCatalog.event($0.eventID).chapterID==ch.id}.reversed()
                        DisclosureGroup("\(ch.title) · \(rows.count) 张") {
                            LazyVStack(alignment:.leading) {
                                ForEach(rows){r in
                                    Text(r.rewardDay).font(.caption).foregroundStyle(.secondary)
                                    ActivityRow(r:r){review=r}
                                }
                            }.padding(.top,12)
                        }
                    }
                }
            }
            .sheet(item:$review){r in
                let id=StoryCatalog.event(r.eventID).chapterID
                PNGExportView(receipt:r,wallpaper:false,stage:r.isDaily ? store.progress(id):StoryCatalog.event(r.eventID).number,blueFlag:store.flagIsBlue,chapterChoices:store.choices(id))
            }
            .sheet(item:$wallpaper){r in
                PNGExportView(receipt:r,wallpaper:true,stage:5,blueFlag:store.flagIsBlue,chapterChoices:store.choices(StoryCatalog.event(r.eventID).chapterID))
            }
        }
    }
}

struct AdventurePrototype: View {
    @Environment(CompanionAudio.self) private var audio
    #if os(visionOS)
    @Environment(\.openWindow) private var openWindow
    @State private var handingOff = false
    #endif
    @Environment(SessionStore.self) private var sessions
    @Environment(\.scenePhase) private var scenePhase
    @State private var abandoning = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 1
    @State private var showStory=false
    @State private var countSteps=false
    private var kind:ActivityKind {sessions.session?.actual ?? .arms}
    private var duration:String {durationText(sessions.session?.segmentSeconds ?? 0)}
    var body: some View {
        NavigationStack {
            VStack(spacing:0) {
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    switch step {
                    case 1: preview
                    case 2: practice
                    case 3: confirmation
                    default: result
                    }
                }.padding(.horizontal,20).padding(.vertical,12).frame(maxWidth:620).frame(maxWidth:.infinity)
            }.id(step).accessibilityIdentifier("prototypeScroll")
                .clipped()
                    actionBar.padding(.horizontal,20).background(cream.shadow(.drop(color:.black.opacity(0.06),radius:6,y:-3)))
            }.background(cream).foregroundStyle(Palette.ink)
                .navigationTitle(step==4 ? "活动成果":step==3 ? "完成确认":kind.journeyName).inlineTitle()
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button("返回") {sessions.saveForExit();dismiss()} }
                }
        }
        .onAppear {
            countSteps=sessions.session?.countSteps ?? false
            switch sessions.session?.phase {
            case .completed: step=4
            case .awaitingConfirmation: step=3
            case .paused,.ready,.active: step=2
            default: step=1
            }
        }
        .onChange(of:sessions.session?.phase) { _, phase in
            if phase == .awaitingConfirmation { step=3 }
            if phase == .completed { step=4 }
            audio.update(phase:phase)
        }
        .onChange(of:scenePhase) { _, phase in
            #if os(visionOS)
            if phase != .active && !handingOff { sessions.saveForExit();audio.stop() }
            #else
            if phase != .active { sessions.saveForExit();audio.stop() }
            #endif
        }
        .onDisappear {
            if sessions.session?.phase == .preview && sessions.session?.activeSeconds==0 { sessions.abandon() }
            #if os(visionOS)
            if !handingOff { sessions.saveForExit();audio.stop() }
            #else
            sessions.saveForExit();audio.stop()
            #endif
        }
        .alert("存档提示",isPresented:Binding(get:{sessions.errorMessage != nil},set:{if !$0 { sessions.dismissError() }})) {
            Button("重试") { if sessions.loadBlocked { sessions.reload() } else { sessions.retrySave() } }
            Button("稍后",role:.cancel) { sessions.dismissError() }
        } message: { Text(sessions.errorMessage ?? "") }
        .confirmationDialog("放弃这次未完成活动？",isPresented:$abandoning,titleVisibility:.visible) {
            Button("放弃进度",role:.destructive) { sessions.abandon();dismiss() }
        } message: { Text("只清除此会话，不影响已经确认的记录。") }
    }
    private var actionBar: some View {
        VStack(spacing:10) {
            switch step {
            case 1:
                GreenButton(title:"开始活动 · 准备3秒") {
                    sessions.setStepChoice(countSteps)
                    guard sessions.errorMessage==nil else{return}
                    audio.prepare(sessions.session?.id);sessions.start();guard sessions.session?.phase == .ready else {return}
                    #if os(visionOS)
                    handingOff=true;openWindow(id:"practice",value:"current");dismiss()
                    #else
                    step=2
                    #endif
                }
                    .accessibilityIdentifier("enterPractice")
            case 2:
                HStack(spacing:16) {
                    Button(sessions.session?.phase == .paused ? "继续" : "暂停") {
                        if sessions.session?.phase == .paused { sessions.start() } else { sessions.pause() }
                    }.buttonStyle(.borderedProminent).foregroundStyle(.white).accessibilityIdentifier("pauseResume")
                    Button("暂停并退出") {sessions.saveForExit();dismiss()}
                }.controlSize(.large).frame(maxWidth:.infinity)
            case 3:
                GreenButton(title:"我完成了") { if sessions.confirm() != nil { step=4 } }
                    .accessibilityIdentifier("confirmPrototype")
                HStack {
                    Button("再练30秒") { sessions.extend();sessions.start();if sessions.session?.phase == .ready {step=2} }
                    Spacer()
                    Button("稍后确认") { dismiss() }
                }.frame(minHeight:44)
            default:
                if let item=sessions.itinerary.first {
                    GreenButton(title:"下一项 · "+item.kind.title+" "+durationText(Double(item.seconds))) {
                        if sessions.prepareNext() {
                            showStory=false;countSteps=false;step=1
                        }
                    }.accessibilityIdentifier("nextItem")
                } else {
                    GreenButton(title:"回到今日计划") {dismiss()}.accessibilityIdentifier("returnPlan")
                }
                Button("带着微光回岛"){dismiss();sessions.destination="岛屿"}.accessibilityIdentifier("returnIsland")
            }
        }
        .padding(.vertical,10)
        .frame(maxWidth:620).frame(maxWidth:.infinity)

        .foregroundStyle(Palette.ink).tint(forest)
    }
    private var preview: some View {
        VStack(alignment:.leading,spacing:14) {
            JourneyScene(kind:kind,progress:sessions.session?.progress ?? 0)
            Label("\(kind.title)  ·  \(duration)",systemImage:kind.symbol).font(.title3.bold())
            MovementGuide(kind:kind)
            if kind == .walk {
                if sessions.canCount {Toggle("读取本次散步的设备步数",isOn:$countSteps)
                        .onChange(of:countSteps) {_,on in if on {sessions.requestStepAccess()} }
                    if countSteps && !sessions.sensorMessage.isEmpty { Text(sessions.sensorMessage).font(.caption) }}
                Text(sessions.canCount ? "步数仅保存在本机。不授权也可正常计时。":"此设备不支持计步，本次仅计时。").font(.caption)
            }
            Text(kind.note).font(.subheadline)
            if let s=sessions.session,s.progress>0 { Text("本次剩余 \(Int(ceil(s.remaining))) 秒") }
            CompanionMusicControls()
            Text("按计时与本人确认记录，不识别动作次数。离开应用会暂停。").font(.footnote).foregroundStyle(.secondary)
        }
    }
    private var practice: some View {
        VStack(spacing:12) {
            if let current=sessions.session { JourneyTimer(session:current) }
            if !sessions.sensorMessage.isEmpty {Text(sessions.sensorMessage).font(.caption)}
            CompanionMusicControls()
            Text("离开应用自动暂停，回来后可以继续。").font(.footnote).foregroundStyle(.secondary)
            Button("放弃本次活动",role:.destructive) { abandoning=true }.frame(minHeight:44)
        }
    }
    private var confirmation: some View {
        VStack(alignment:.leading,spacing:16) {
            JourneyScene(kind:kind,progress:1,elapsed:sessions.session?.activeSeconds ?? 0)
            Text(kind.message(1)).font(.title3.bold())
            Text("已到达本次目标").font(.headline)
            Text("\(kind.title) · 有效计时 \(Int(sessions.session?.activeSeconds ?? 0)) 秒")
            if let s=sessions.session, s.countSteps==true {
                Text(s.steps.map{"设备已记录 \($0) 步"} ?? "本次未取得步数，仅记录计时").font(.caption)
            }
            if sessions.willUnlock,let event=sessions.nextEvent {
                DisclosureGroup("达标故事 · 可选回应") {
                    Text(event.opening).lineSpacing(4)
                    ForEach(0..<2,id:\.self){i in
                        Button {sessions.selectReply(i)} label:{
                            Label(event.choices[i],systemImage:sessions.session?.choice==i ? "checkmark.circle.fill":"circle")
                        }.padding(.vertical,5)
                    }
                }
            }
            Text("确认完成后才会保存成果。选「稍后确认」，下次可以从这里继续。").font(.subheadline).foregroundStyle(.secondary)
        }
    }
    private var result: some View {
        VStack(alignment:.leading,spacing:16) {
            if let r=sessions.receipt {
                MotionSummary(receipt:r)
                if !r.isDaily {
                    DisclosureGroup("阅读今日故事 · 也可以稍后在旅程回看",isExpanded:$showStory){
                        ReceiptDetail(receipt:r)
                        if sessions.chapterComplete {ChapterCollectionView(chapterID:sessions.currentChapter.id)}
                    }
                }
            }
        }
    }
}

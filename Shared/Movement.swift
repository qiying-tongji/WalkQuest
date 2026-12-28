import SwiftUI
import Charts

let motionInk=Color(red:0.12,green:0.33,blue:0.26)
let oat=Color(red:1,green:0.978,blue:0.918)
let moss=Color(red:0.88,green:0.92,blue:0.82)
let amber=Color(red:0.72,green:0.42,blue:0.18)

struct GoalLine:View {
    @Environment(SessionStore.self) var store
    var body:some View {
        Button {store.motionPage=0;store.destination="运动"} label:{
            HStack(spacing:9) {
                Text("今日运动")
                ProgressView(value:store.fraction).tint(motionInk)
                Text("\(durationText(store.todayMoving)) / \(store.goal) 分钟").monospacedDigit()
                Image(systemName:store.remainingGoal==0 ? "checkmark.circle.fill":"chevron.right")
            }.font(.caption.bold()).frame(minHeight:27).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("homeMovement")
    }
}
struct GoalEditor:View {
    @Environment(SessionStore.self) var store
    @Environment(\.dismiss) var dismiss
    @State var minutes:Int
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    Text("每天想动多久？").font(.system(.title,design:.serif,weight:.bold))
                    Text("可以分几次完成。调整目标会重排今天剩余的计划，已完成的运动和过去的目标都保留。")
                    HStack {
                        ForEach([5,10,20],id:\.self){ n in
                            Button("\(n) 分钟"){minutes=n}.frame(maxWidth:.infinity,minHeight:46)
                                .background(minutes==n ? motionInk:moss,in:Capsule()).foregroundStyle(minutes==n ? .white:motionInk)
                                .accessibilityIdentifier("goal-\(n)")
                        }
                    }.buttonStyle(.plain)
                    Stepper("自定义 · \(minutes) 分钟",value:$minutes,in:1...120)
                    GreenButton(title:"应用目标"){if store.setGoal(minutes){dismiss()}}.accessibilityIdentifier("saveGoal")
                    .disabled(store.hasWork)
                    if store.hasWork {Text("先完成或放弃进行中的活动，再调整目标。")}
                    if let error=store.errorMessage {Text(error)}
                    Text("微光怎么算").font(.headline)
                    Text("当天首次运动 +10，每累计满一分钟 +5，首次通过运动达到当天目标 +20。每天合计最多 90 微光，未满一分钟的零头当天累计。休息单独记录。").font(.subheadline).lineSpacing(4)
                    Text("调低目标不会补发剧情，每天最多解锁一段故事。").font(.caption)
                }.padding(22)
            }.foregroundStyle(motionInk).background(oat.ignoresSafeArea())
                .toolbar{Button("取消"){dismiss()}}
        }.tint(motionInk)
    }
}
struct ProgressGarden:View {
    @Environment(SessionStore.self) private var store
    private var progressText:String {
        let seconds=Int(store.todayMoving)
        if seconds%60==0 {return "\(seconds/60)"}
        return String(format:"%d:%02d",seconds/60,seconds%60)
    }
    var body:some View {
        HStack(spacing:16) {
            ZStack {
                Circle().fill(oat)
                Circle().strokeBorder(Color(red:0.88,green:0.86,blue:0.74),lineWidth:9)
                Circle().inset(by:4.5).trim(from:0,to:store.fraction).stroke(motionInk,style:.init(lineWidth:9,lineCap:.round)).rotationEffect(.degrees(-90))
                VStack(spacing:1) {
                    Text(progressText).font(.system(size:38,weight:.bold,design:.serif))
                    Text("/ \(store.goal) 分钟").font(.caption)
                }.padding(.horizontal,12).lineLimit(1).minimumScaleFactor(0.55)
            }.frame(width:112,height:112)
            VStack(alignment:.leading,spacing:6) {
                Text("今日运动  \(Int(store.fraction*100))%").font(.caption.bold()).foregroundStyle(.brown)
                Text(store.remainingGoal==0 ? "今日已达标":"还差 "+durationText(Double(store.remainingGoal))).font(.system(.title3,design:.serif,weight:.bold))
                Text(store.remainingGoal==0 ? "去海边坐坐吧。":"分几次完成也很好。").font(.caption)
            }
            Spacer(minLength:0)
        }.padding(16).frame(maxWidth:.infinity).background {
            GeometryReader {g in
                Image("Bay").resizable().scaledToFill().frame(width:g.size.width,height:g.size.height,alignment:.top)
                    .overlay(LinearGradient(colors:[oat.opacity(0.95),oat.opacity(0.76),oat.opacity(0.52)],startPoint:.leading,endPoint:.trailing))
            }
        }.clipShape(RoundedRectangle(cornerRadius:20)).accessibilityElement(children:.ignore)
            .accessibilityLabel("今日运动 \(durationText(store.todayMoving))，目标 \(store.goal) 分钟").accessibilityIdentifier("dailyProgress")
    }
}
struct DailyPlanView:View {
    @Environment(SessionStore.self) var store
    let begin:()->Void
    let resume:()->Void
    let review:(CompletionReceipt)->Void
    @State private var chat=false
    @State private var edit:MotionItem?
    @State private var adding=false
    var body:some View {
        let rows=store.itinerary
        let seconds=rows.filter{$0.kind.group != .rest}.reduce(0){$0+$1.seconds}
        let gap=store.remainingGoal-seconds
        VStack(alignment:.leading,spacing:12) {
            ProgressGarden()
            if store.hasWork {
                GreenButton(title:store.session?.phase == .awaitingConfirmation ? "确认上一次活动":"继续冒险 · "+(store.session?.actual.title ?? "活动"),action:resume)
                    .accessibilityIdentifier("resumeWorkout")
            } else if let first=rows.first {
                GreenButton(title:"开始冒险 · "+first.kind.title+" "+durationText(Double(first.seconds)),action:begin)
                    .accessibilityIdentifier("startPlan")
            } else {
                Text(store.todayRows.isEmpty ? "添加一个项目，或让阿栗帮你安排。":"今天没有待做项目了。").font(.headline)
            }
            Label(store.storyHint,systemImage:"book.closed").font(.footnote).foregroundStyle(motionInk)
            if let r=store.todayRows.first(where:{!$0.isDaily}) {
                Button("回看今日故事 · "+StoryCatalog.event(r.eventID).title){review(r)}
                    .font(.subheadline.bold())
            }
            HStack {
                Text(rows.isEmpty ? "再安排一点":"按顺序进行").font(.headline)
                Spacer()
                Button {chat=true} label:{Label("阿栗帮我排",systemImage:"sparkles").font(.subheadline.bold())}
                    .accessibilityIdentifier("planChat").disabled(store.hasWork)
            }.padding(.top,6)
            VStack(spacing:0) {
                ForEach(rows.indices,id:\.self) { i in
                    let row=rows[i]
                    HStack(spacing:10) {
                        Text("\(i+1)").font(.caption.bold()).frame(width:26,height:26)
                            .background(i==0 ? motionInk:moss,in:Circle()).foregroundStyle(i==0 ? .white:motionInk)
                        Label(row.kind.title,systemImage:row.kind.symbol).font(.subheadline.bold())
                        Spacer()
                        Text(durationText(Double(row.seconds))).font(.subheadline).monospacedDigit()
                        Menu {
                            Button("调整本次时长"){edit=row}
                            if i>0 {Button("上移"){var a=rows;a.swapAt(i,i-1);store.applyPlan(a)}}
                            if i+1<rows.count {Button("下移"){var a=rows;a.swapAt(i,i+1);store.applyPlan(a)}}
                            Button("移除",role:.destructive){var a=rows;a.remove(at:i);store.applyPlan(a)}
                        } label:{Image(systemName:"ellipsis.circle").frame(width:38,height:45)}
                            .accessibilityLabel("调整"+row.kind.title).accessibilityIdentifier("edit-\(i)").disabled(store.hasWork)
                    }.padding(.leading,10).background(i==0 ? moss:Color.clear,in:RoundedRectangle(cornerRadius:12))
                }
            }
            if !store.hasWork {
                Button {adding=true} label:{Label("添加项目",systemImage:"plus.circle").frame(maxWidth:.infinity,minHeight:42).background(moss,in:Capsule())}
                    .accessibilityIdentifier("addItem")
                if gap>0 {
                    Button("还差 "+durationText(Double(gap))+" 达标 · 补齐安排"){
                        store.applyPlan(rows+store.arrange([.stretch,.march,.walk],seconds:gap))
                    }.font(.subheadline.bold()).accessibilityIdentifier("fillGap")
                }
                if !rows.isEmpty {Text("待运动 "+durationText(Double(seconds))+" · 休息单独记录"+(gap<0 ? "，超出目标的部分也会记录。":"。")).font(.caption)}
            } else {Text("本项结束后可以调整安排。").font(.caption)}
            if !store.todayRows.isEmpty {
                DisclosureGroup("今天已完成 · \(store.todayRows.count) 项"){
                    ForEach(store.todayRows.reversed()){r in
                        Button {review(r)} label:{Label(r.breakdown,systemImage:"checkmark.circle").frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,7)}
                    }
                }
            }
        }
        .sheet(isPresented:$chat){AliChat()}
        .sheet(isPresented:$adding){
            NavigationStack {
                List(ActivityKind.allCases,id:\.self){kind in
                    Button {
                        if store.applyPlan(store.itinerary+[MotionItem(kind,store.duration(kind))]) {adding=false}
                    } label:{
                        HStack{Label(kind.title,systemImage:kind.symbol);Spacer();Text(durationText(Double(store.duration(kind))))}
                    }.accessibilityIdentifier("append-"+kind.rawValue)
                }.navigationTitle("添加到计划末尾").toolbar{Button("取消"){adding=false}}
            }.tint(motionInk)
        }
        .sheet(item:$edit){item in
            DurationSheet(kind:item.kind,seconds:item.seconds,library:false){n in
                guard let i=rows.firstIndex(where:{$0.id==item.id}) ?? rows.firstIndex(where:{$0.kind==item.kind && $0.seconds==item.seconds}) else{return false}
                var a=rows;a[i].seconds=n;return store.applyPlan(a)
            }
        }
    }
}
struct MotionLibrary:View {
    @Environment(SessionStore.self) var store
    @State private var edit:MotionItem?
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            Text("常用时长").font(.title2.bold())
            Text("点项目修改默认时长，同时更新今天还没开始的同名项目。添加和排序在今日计划里完成。").font(.subheadline)
            Button("返回今日计划"){store.motionPage=0}.font(.subheadline.bold())
            if store.hasWork {Text("完成当前活动后再调整时长。").font(.footnote)}
            ForEach(MotionGroup.allCases,id:\.self){group in
                Text(group.rawValue).font(.caption.bold()).foregroundStyle(.secondary)
                ForEach(ActivityKind.allCases.filter{$0.group==group},id:\.self){k in
                    Button {edit=MotionItem(k,store.duration(k))} label:{
                        HStack{Label(k.title,systemImage:k.symbol);Spacer();Text(durationText(Double(store.duration(k))));Image(systemName:"slider.horizontal.3")}
                            .padding(14).background(moss,in:RoundedRectangle(cornerRadius:14))
                    }.disabled(store.hasWork).accessibilityIdentifier("library-"+k.rawValue)
                }
            }
        }.sheet(item:$edit){item in
            DurationSheet(kind:item.kind,seconds:item.seconds,library:true){store.setDuration(item.kind,$0)}
        }
    }
}
private struct DurationSheet:View {
    @Environment(\.dismiss) var dismiss
    let kind:ActivityKind
    @State var seconds:Int
    let library:Bool
    let save:(Int)->Bool
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18){
                    Text(library ? "修改常用时长和今天待做的同名项目。":"只修改今天的这一项。")
                    WorkoutDuration(seconds:$seconds,kind:kind)
                    GreenButton(title:"保存时长"){if save(seconds){dismiss()}}.accessibilityIdentifier("saveDuration")
                    MovementGuide(kind:kind)
                }.padding(20)
            }.navigationTitle(kind.title).toolbar{Button("取消"){dismiss()}}
                .foregroundStyle(motionInk).background(oat)
        }.tint(motionInk)
    }
}
struct WorkoutDuration:View {
    @Binding var seconds:Int
    let kind:ActivityKind
    var body:some View {
        VStack(alignment:.leading,spacing:9){
            HStack {
                ForEach(Array(Set([Int(kind.seconds(easy:true)),60,120,300])).sorted(),id:\.self){n in
                    Button(durationText(Double(n))){seconds=n}.font(.caption.bold())
                        .frame(maxWidth:.infinity,minHeight:39)
                        .background(seconds==n ? motionInk:moss,in:Capsule()).foregroundStyle(seconds==n ? .white:motionInk)
                        .accessibilityIdentifier("seconds-\(n)")
                }
            }.buttonStyle(.plain)
            Stepper("时长 · "+durationText(Double(seconds)),onIncrement:seconds>=1200 ? nil:{seconds=min(1200,(seconds/60+1)*60)},onDecrement:seconds<=60 ? nil:{seconds=max(60,(seconds-1)/60*60)})
        }
    }
}
struct MovementGuide:View {
    let kind:ActivityKind
    @Environment(\.accessibilityReduceMotion) var reduced
    @Environment(SessionStore.self) var store
    private var steps:[String] {
        switch kind {
        case .walk:["选好路线，收起手机","按自己的节奏走，停稳后再操作"]
        case .march:["站稳，双手自然垂下","左右脚交替抬起，轻轻落下"]
        case .arms:["双臂放松垂下","缓慢抬至舒适高度，再放下"]
        case .gaze:["移开屏幕，望向远处","让视线自然停留"]
        case .eyesRest:["坐稳，轻轻闭眼","准备好后慢慢睁眼"]
        case .squat:["双脚站稳，屈膝微蹲","慢慢回到站立姿势"]
        case .shoulder:["放松双肩，看向前方","轻轻提肩，再慢慢放松"]
        case .stretch:["从座椅旁站稳","伸展手臂，再回到自然站姿"]
        case .ankle:["坐稳，脚跟着地","缓慢抬起脚尖，再放下"]
        case .timed:["选择自己熟悉的活动","按自己的节奏完成"]
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:7){
            TimelineView(.periodic(from:.now,by:2)){frame in
                let index=reduced || store.life.preferences.reduceMotion ? -1:Int(frame.date.timeIntervalSince1970/2)%2
                HStack(spacing:12) {
                    ForEach(0..<2){i in
                        VStack(spacing:7){
                            if kind.group == .rest {
                                Image(systemName:kind == .eyesRest ? (i==0 ? "eye":"eye.closed"):(i==0 ? "iphone":"mountain.2")).font(.system(size:28)).frame(height:54)
                            } else {MovementPose(kind:kind,end:i==1)}
                            Text("\(i+1) · "+steps[i]).font(.caption).multilineTextAlignment(.center)
                        }.padding(9).frame(maxWidth:.infinity,minHeight:100).background(index==i ? moss:.white.opacity(0.55),in:RoundedRectangle(cornerRadius:15))
                    }
                }
            }
            if kind.group == .rest {Text("本次放松单独记录，不计入运动目标，也不推进剧情。").font(.caption)}
        }
    }
}
struct MotionSummary:View {
    @Environment(SessionStore.self) var store
    let receipt:CompletionReceipt
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            HStack(spacing:12){
                Image(store.chapterFinished(1) ? "Xiaoman":"Ali").resizable().scaledToFit().frame(width:80,height:84)
                VStack(alignment:.leading,spacing:4) {
                    Text(receipt.moving==0 ? "给自己留一点安静。":store.remainingGoal==0 ? "今天的目标达成啦！":"今天又前进了一点。").font(.system(.title3,design:.serif,weight:.bold))
                    Text(receipt.moving==0 ? "小岛一直都在。":store.remainingGoal==0 ? "今天的风正好，去海边坐坐吧。":"再动 "+durationText(Double(store.remainingGoal))+" 就到今日目标了。").font(.caption)
                }
            }
            Divider()
            Text(receipt.moving>0 ? "本次运动 · "+durationText(receipt.moving):"放松已记录").font(.system(.title2,design:.serif,weight:.bold)).accessibilityIdentifier("workoutResult")
            Text(receipt.breakdown)
            if let steps=receipt.steps {Label("设备已记录 \(steps) 步",systemImage:"shoeprints.fill")}
            Text("今日运动 "+durationText(store.todayMoving)+" / \(store.goal) 分钟")
            ProgressView(value:store.fraction).tint(motionInk)
            Label("本次到账 \(receipt.amount) 微光",systemImage:"sparkles").font(.headline)
            if receipt.goalAward==true {Text("今日运动目标已达成")}

            if receipt.amount==0 && receipt.moving>0 {Text("不足一分钟会在今天累计。达到每日上限后仍能记录。").font(.caption)}
            if !receipt.isDaily {Label("故事推进 · "+StoryCatalog.event(receipt.eventID).title,systemImage:"book")}
            if receipt.moving==0 {Text("休息时间单独保存，不扣微光。")}
        }.padding(17).frame(maxWidth:.infinity,alignment:.leading).background(moss,in:RoundedRectangle(cornerRadius:18)).foregroundStyle(motionInk)
    }
}
private struct ChartDay:Identifiable {
    let id:Date
    let seconds:Double
}
struct MotionStats:View {
    @Environment(SessionStore.self) var store
    let openDay:(Date)->Void
    let weekly:()->Void
    @State private var month=false
    private var cal:Calendar {store.rewardCalendar}
    private var span:DateInterval {_ = store.dayRevision;return cal.dateInterval(of:month ? .month:.weekOfYear,for:store.now)!}
    private var rows:[CompletionReceipt]{store.archive.receipts.filter{$0.confirmedAt>=span.start && $0.confirmedAt<span.end}}
    private var days:[ChartDay]{
        let group=Dictionary(grouping:rows,by:\.rewardDay)
        return (0..<cal.dateComponents([.day],from:span.start,to:span.end).day!).compactMap{i in
            guard let date=cal.date(byAdding:.day,value:i,to:span.start) else{return nil}
            let total=group[store.rewardDay(date)]?.reduce(0){$0+$1.moving} ?? 0
            return ChartDay(id:date,seconds:total)
        }
    }
    var body:some View {
        let records=rows
        let data=days
        let total=records.reduce(0){$0+$1.moving}
        let rest=records.reduce(0){$0+$1.segments.seconds(.rest)}
        let maxTime=max(60,data.map(\.seconds).max() ?? 0)
        let steps=records.compactMap(\.steps)
        VStack(alignment:.leading,spacing:12){
            HStack {
                Text("\(cal.component(.month,from:span.start)) 月 \(cal.component(.day,from:span.start)) 日起 · 分钟").font(.caption)
                Spacer()
                Picker("范围",selection:$month){Text("本周").tag(false);Text("本月").tag(true)}.pickerStyle(.segmented).frame(width:145)
            }
            Text(durationText(total)).font(.system(.largeTitle,design:.serif,weight:.bold)).accessibilityIdentifier("periodMotion")
            Chart(data){day in
                BarMark(x:.value("日期",day.id,unit:.day,calendar:cal),y:.value("分钟",day.seconds/60))
                    .foregroundStyle(cal.isDate(day.id,inSameDayAs:store.now) ? amber:motionInk.opacity(0.68))
                    .cornerRadius(5)
                    .annotation(position:.top) {if !month && day.seconds>0 {Text(day.seconds<60 ? "<1":"\(Int(day.seconds)/60)").font(.caption2).foregroundStyle(motionInk)}}
            }.chartYScale(domain:0...maxTime/60*1.25).chartYAxis(.hidden)
                .chartXAxis{
                    AxisMarks(values:data.enumerated().filter{!month || $0.offset%5==0}.map{$0.element.id}){ value in
                        AxisValueLabel(centered:true) {
                            if let d=value.as(Date.self) {
                                Text(month ? "\(cal.component(.day,from:d))":["日","一","二","三","四","五","六"][cal.component(.weekday,from:d)-1]).foregroundStyle(motionInk)
                            }
                        }
                    }
                }.chartOverlay {proxy in
                    GeometryReader{geo in
                        Rectangle().fill(.clear).contentShape(Rectangle()).onTapGesture{p in
                            if let frame=proxy.plotFrame,let d:Date=proxy.value(atX:p.x-geo[frame].minX),span.contains(d),d<=store.now {openDay(d)}
                        }
                    }
                }.environment(\.timeZone,cal.timeZone).environment(\.calendar,cal).frame(height:145)
                .accessibilityHint("点击柱形查看当天记录")
            if total==0 {Text("完成一次运动，就能在这里看到第一根柱子。").font(.caption)}
            Divider()
            HStack {
                metric(data.filter{$0.seconds>0}.count,"运动天数")
                metric(records.filter{$0.moving>0}.count,"运动次数")
                metric(data.filter{$0.seconds>=Double(store.target(store.rewardDay($0.id))*60)}.count,"达标天数")
            }
        }.padding(16).background(LinearGradient(colors:[moss,oat],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:20))
        Text("运动分布").font(.system(.headline,design:.serif))
        ForEach(MotionGroup.allCases.filter{$0 != .rest},id:\.self){g in
            let n=records.reduce(0){$0+$1.segments.seconds(g)}
            if n>0 || (total==0 && g != .free) {
                HStack {
                    Text(g.rawValue).font(.subheadline)
                    ProgressView(value:n/Swift.max(1,total)).tint(g == .stretch ? amber:motionInk)
                    Text(durationText(n)).font(.caption)
                }
            }
        }
        Text(rest>0 ? "另有 "+durationText(rest)+"放松，单独记录。":"放松休息单独记录。").font(.caption)
        if !steps.isEmpty {Text("已同步设备步数 · \(steps.reduce(0,+)) 步").font(.subheadline)}
        Button(action:weekly){HStack{Label("本周回顾",systemImage:"leaf");Spacer();Image(systemName:"chevron.right")}.padding(13).background(amber.opacity(0.1),in:RoundedRectangle(cornerRadius:14))}.accessibilityIdentifier("statsWeek")
        Text("累计运动 "+durationText(store.archive.receipts.reduce(0){$0+$1.moving})).font(.subheadline)
    }
    private func metric(_ n:Int,_ text:String)->some View {
        VStack{Text("\(n)").font(.system(.title2,design:.serif,weight:.bold));Text(text).font(.caption)}.frame(maxWidth:.infinity)
    }
}

// Two reference poses remain visible with Reduce Motion enabled.
private struct MovementPose:View {
    let kind:ActivityKind
    let end:Bool
    var body:some View {
        Canvas { c,size in
            c.translateBy(x:(size.width-64)/2,y:0)
            let green=motionInk,far=Color(red:0.41,green:0.60,blue:0.48)
            func line(_ points:[CGPoint],_ ink:Color,_ w:Double){
                var p=Path();p.addLines(points)
                c.stroke(p,with:.color(ink),style:.init(lineWidth:w,lineCap:.round,lineJoin:.round))
            }
            func xy(_ x:Double,_ y:Double)->CGPoint {.init(x:x,y:y)}
            let seated=kind == .ankle
            let bend=kind == .squat && !end
            let walk=end && (kind == .walk || kind == .timed)
            let march=end && kind == .march
            let raised=end && (kind == .arms || kind == .stretch)
            let x:Double=seated ? 23:32
            let hip=xy(bend ? 24:x,bend ? 42:seated ? 40:33)
            let shoulder=xy(bend ? 34:x,hip.y-16)
            let lift:Double=end && kind == .shoulder ? 3:0
            c.fill(Path(ellipseIn:CGRect(x:8,y:57,width:49,height:5)),with:.color(green.opacity(0.12)))
            if seated {
                line([xy(16,58),xy(16,43),xy(32,43),xy(32,58)],amber,3)
            }
            for sign:Double in [-1,1] {
                let back=sign<0,color=back ? far:green
                var knee=xy(32+sign*4,45),foot=xy(32+sign*7,57)
                if walk { knee=xy(34+sign*7,44);foot=xy(32+sign*13,56) }
                if march && !back {knee=xy(45,33);foot=xy(45,45)}
                if bend {knee=xy(37+sign*3,44);foot=xy(32+sign*2,57)}
                if seated {knee=xy(37+sign*3,41);foot=xy(37+sign*3,57)}
                line([hip,knee,foot,xy(foot.x+5,foot.y-(seated && end && !back ? 4:0))],color,4.1)
            }
            line([hip,shoulder],green,10)
            for sign:Double in [-1,1] {
                let base=xy(shoulder.x+sign*5,shoulder.y-lift)
                let elbow=xy(base.x+sign*(raised ? 7:4),base.y+(raised ? -6:8))
                var hand=xy(elbow.x+sign*(raised ? 6:1),elbow.y+(raised ? -7:8))
                if bend || seated {hand=xy(elbow.x+9,elbow.y+2)}
                if (walk || march) && sign<0 {hand=xy(elbow.x+7,elbow.y-3)}
                line([base,elbow,hand],sign<0 ? far:green,3.7)
            }
            c.fill(Path(ellipseIn:CGRect(x:shoulder.x-5.5,y:shoulder.y-15,width:11,height:11)),with:.color(amber))
        }.frame(height:63).accessibilityHidden(true)
    }
}

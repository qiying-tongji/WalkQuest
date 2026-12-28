import SwiftUI
import AVFoundation

private let pine = Color(red:0.12,green:0.30,blue:0.25)
private let paper = Color(red:1,green:0.975,blue:0.90)
private enum Destination:String,Identifiable {
    case workshop,settings,resources,chat,letter
    var id:String { rawValue }
}

struct FoundationHome: View {
    @Environment(SessionStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @State private var localHour=Calendar.current.component(.hour,from:Date())
    #if os(visionOS)
    @Environment(\.openWindow) private var openWindow
    #endif
    @State private var sheet:Destination?
    @State private var selection=0
    @AppStorage("bayLighting") private var weather=0
    @State private var sound=false
    @State private var player:AVAudioPlayer?
    @State private var visible=false
    @State private var shore:Int?=0
    @State private var focus=false
    @State private var offset=CGSize.zero
    @GestureState private var drag=CGSize.zero
    private var resting:Bool { reduce || store.life.preferences.reduceMotion }
    private var chapter:Int { store.chapterFinished(1) ? 2 : 1 }
    private var place:Int { selection==0 ? chapter : selection }
    private var locked:Bool { place==2 && chapter==1 }
    private var done:Bool { store.chapterFinished(place) }
    private var lighting:Int {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--sunset") { return 1 }
        #endif
        if weather != 0 { return weather }
        switch localHour {
        case 6..<17:return 3
        case 17..<19:return 1
        default:return 2
        }
    }
    private var night:Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--sunset") { return false }
        #endif
        return lighting==2
    }
    private var heading:String {
        if store.hasWork {return store.session?.actual.title ?? "今日运动"}
        if locked { return "还没到站的列车" }
        if done { return place==1 ? "海上有了回家的光" : "小满留在了岛上" }
        if let row=store.todayRows.first(where:{!$0.isDaily}),StoryCatalog.event(row.eventID).chapterID==place {return StoryCatalog.event(row.eventID).title}
        return StoryCatalog.chapter(place).events[store.progress(place)].title
    }
    private var line:String {
        if store.hasWork {return "已保留上次的进度，回到今日计划就能继续。"}
        if store.storyToday && !done && !locked {return "今天的故事已点亮。可以在今日计划里回看，明天达标后再继续。"}
        if locked { return "等灯塔亮了，邮差小满就能搭船来岛上了。" }
        if done { return place==1 ? "阿栗在塔下留了盏灯。沿海边的小路去看看车站吧。" : "点小满读回信，或陪她去收信。灯塔那边，阿栗也在等你。" }
        if store.completedCount==0 { return "渡船改道后，阿栗一直守着熄灭的灯塔。今天，潮水送来一封信，写着「给愿意停一停的人」。运动达标后，一起拆信吧。" }
        return "运动达标后，和"+StoryCatalog.chapter(place).role+"一起"+StoryCatalog.chapter(place).events[store.progress(place)].objective+"。"
    }
    private var action:String {
        if store.hasWork {return "今日计划 · 继续冒险"}
        return store.itinerary.isEmpty ? "查看今日计划":"今日计划 · 准备冒险"
    }
    private func select(_ value:Int) {
        withAnimation(resting ? nil : .easeInOut(duration:0.32)) {
            selection=value;offset = .zero;focus=false
        }
    }
    private func start() {store.motionPage=0;store.destination="运动"}
    private func updateAudio() {
        guard visible && sound && phase == .active && sheet==nil else { player?.pause();return }
        if player==nil, let data=NSDataAsset(name:"Surf")?.data {
            try? AVAudioSession.sharedInstance().setCategory(.ambient,options:.mixWithOthers)
            player=try? AVAudioPlayer(data:data)
            player?.volume=0.42;player?.numberOfLoops = -1
        }
        if player?.play() != true { sound=false }
    }
    var body:some View {
        GeometryReader { proxy in
            #if os(visionOS)
            let wide=proxy.size.width >= 520
            #else
            let wide=proxy.size.width>proxy.size.height
            #endif
            let width=wide ? min(proxy.size.width*0.50,proxy.size.height*0.74) : proxy.size.width
            ScrollView {
                if wide {
                    HStack(spacing:18) {
                        bay(width:width)
                        panel.frame(maxWidth:420)
                    }.frame(maxWidth:.infinity,minHeight:proxy.size.height)
                } else {
                    VStack(spacing:0) {
                        bay(width:width)
                        panel.padding(.top,-20)
                    }.padding(.bottom,10)
                }
            }.scrollIndicators(.hidden).accessibilityIdentifier("homeScroll")
        }
        #if os(iOS)
        .background(paper.ignoresSafeArea())
        #endif
        #if os(iOS)
        .toolbar(.hidden,for:.navigationBar)
        #endif
        .sheet(item:$sheet) { destination in
            switch destination {
            case .letter: NavigationStack {
                ScrollView {
                    VStack(spacing:16) {
                        StationPostcard(stage:5)
                        FirstLetter(text:StoryCatalog.chapter(2).letter,heading:"小满的回信")
                        StationTicket()
                    }.padding(20).foregroundStyle(pine)
                }.background(paper).navigationTitle("海湾站").toolbar {Button("回岛"){sheet=nil}}
            }
            case .chat: AliChat()
            case .workshop: IslandWorkshop(initial:locked ? 1:place, lighting:lighting)
            case .settings: IslandSettingsView()
            case .resources: ResourceCenterView()
            }
        }
        .task(id:phase) {
            while phase == .active && !Task.isCancelled {
                localHour=Calendar.current.component(.hour,from:Date())
                try? await Task.sleep(for:.seconds(60))
            }
        }
        .onAppear { visible=true;updateAudio() }
        .onDisappear { visible=false;updateAudio() }
        .onChange(of:phase) { updateAudio() }
        .onChange(of:sound) { updateAudio() }
        .onChange(of:sheet) { _,new in
            if new==nil && sheet==nil && selection==2 && !store.chapterFinished(1) { selection=0 }
            updateAudio()
        }
    }
    private var away:Bool { shore==1 }
    private func turn(_ page:Int) {
        withAnimation(resting ? nil : .easeInOut(duration:0.38)) { shore=page }
    }
    private var panel:some View {
        Group {
            if away {
                VStack(alignment:.leading,spacing:9) {
                    Text("未开放的区域  ·  第三章与第四章").font(.caption.bold()).foregroundStyle(.secondary)
                    Text("雾的那一边").font(.system(.title2,design:.serif,weight:.bold))
                    Text("远处的故事还在准备中。两章旅程结束后，海湾仍有日常可以回来走走。").font(.subheadline).fixedSize(horizontal:false,vertical:true)
                    GreenButton(title:"回到海湾"){ turn(0) }.accessibilityIdentifier("returnBay")
                }.padding(20).foregroundStyle(pine).background(paper,in:RoundedRectangle(cornerRadius:26))
            } else { bayPanel }
        }
    }
    private func bay(width w:CGFloat)->some View {
        let h=w*1.34
        return ZStack(alignment:.top) {
            ScrollView(.horizontal) {
                HStack(spacing:0) {
                    nearShore(width:w).id(0)
                    FarShore(w:w,night:night).id(1)
                }.scrollTargetLayout()
                    .overlay {
                        let mist=night ? Color(red:0.45,green:0.49,blue:0.59):paper
                        LinearGradient(colors:[mist.opacity(0),mist.opacity(0.95),mist.opacity(0)],startPoint:.leading,endPoint:.trailing)
                            .frame(width:w*0.19).allowsHitTesting(false)
                    }
            }.scrollIndicators(.hidden).scrollTargetBehavior(.paging)

                .scrollPosition(id:$shore,anchor:.center).scrollDisabled(focus)
                .accessibilityIdentifier("coastMap")
            bar
            if !focus && !away {
                Button {turn(1)} label:{
                    Label("远处的雾",systemImage:"arrow.right")
                        .font(.caption.bold()).padding(.horizontal,14).padding(.vertical,9)
                        .foregroundStyle(paper).background(pine.opacity(0.92),in:Capsule())
                        .frame(minHeight:44)
                }.buttonStyle(.plain).accessibilityIdentifier("changeShore")
                    .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomTrailing)
                    .padding(.bottom,30).padding(.trailing,12)
            }
        }.frame(width:w,height:h).clipped()
    }
    private var bayPanel:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text(place==1 ? "第一章  ·  海边的来信" : "第二章  ·  归来的列车")
                Spacer()
                ForEach(0..<5,id:\.self) { n in
                    Image(systemName:n<store.progress(place) ? "diamond.fill":"diamond")
                }
            }.font(.caption.weight(.semibold)).foregroundStyle(Color(red:0.57,green:0.32,blue:0.11))
            Text(heading).font(.system(.title2,design:.serif,weight:.bold))
            Text(line).font(.subheadline).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
            GoalLine()
            HStack(spacing:10) {
                Button(action:start) { Text(action).font(.headline)
                    .frame(maxWidth:.infinity,minHeight:48).background(pine,in:Capsule()).foregroundStyle(.white)
                    .contentShape(Capsule()) }.accessibilityIdentifier("startAdventure")
                Button { sheet = .workshop } label: {
                    Label("布置",systemImage:"chair.lounge").padding(.horizontal,15).frame(minHeight:48).background(pine.opacity(0.10),in:Capsule())
                }.accessibilityIdentifier("openWorkshop")
            }.buttonStyle(.plain)
        }.padding(20).foregroundStyle(pine).background(paper,in:RoundedRectangle(cornerRadius:26))
    }
    private func tag(_ id:Int) -> some View {
        Button { select(id) } label: {
            HStack(spacing:5) {
                Image(systemName:store.chapterFinished(id) ? "checkmark.circle.fill" : id==2 && chapter==1 ? "lock.fill" : "sparkle")
                Text(id==1 ? "灯塔":"车站")
            }.font(.caption.bold()).padding(.horizontal,12).padding(.vertical,7)
                .foregroundStyle(place==id ? paper:pine).background(place==id ? pine:paper,in:Capsule())
                .overlay(Capsule().stroke(paper.opacity(0.85),lineWidth:1))
                .shadow(color:.black.opacity(0.2),radius:4,y:2).frame(minHeight:44)
        }.buttonStyle(.plain).accessibilityIdentifier("bayPlace\(id)")
    }
    private var bar:some View {
        HStack(spacing:6) {
            Menu {
                Button("小岛设置",systemImage:"gearshape"){sheet = .settings}
                Button("资源中心",systemImage:"arrow.down.circle"){sheet = .resources}
                Divider()
                Picker("海湾光线",selection:$weather) {
                    Text("跟随本地时间").tag(0);Text("晴昼").tag(3);Text("夕照").tag(1);Text("夜色").tag(2)
                }
            } label: {
                HStack(spacing:5) { Text(store.life.preferences.islandName).lineLimit(1);Image(systemName:"chevron.down").font(.caption2) }
                    .padding(.horizontal,14).frame(height:40).background(paper,in:Capsule())
            }
            Spacer(minLength:0)
            Label("\(store.balance)",systemImage:"sparkles").padding(.horizontal,12).frame(height:40).background(paper,in:Capsule()).accessibilityLabel("余额 \(store.balance) 微光")
            Button { sound.toggle() } label:{ Image(systemName:sound ? "speaker.wave.2":"speaker.slash").frame(width:42,height:42).background(paper,in:Circle()) }.accessibilityLabel(sound ? "关闭海浪声":"播放海浪声")
            if !away { Button {
                withAnimation(resting ? nil : .easeInOut(duration:0.3)) { focus.toggle(); offset = .zero }
            } label:{ Image(systemName:focus ? "minus.magnifyingglass":"plus.magnifyingglass").frame(width:42,height:42).background(paper,in:Circle()) }.accessibilityLabel(focus ? "回到全景":"放大海湾，可拖动") }
        }.font(.subheadline.bold()).foregroundStyle(pine).buttonStyle(.plain).padding(12)
    }
    private func nearShore(width w:CGFloat)->some View {
        let h=w*1.34
        let scale:CGFloat=focus ? 1.55:1
        let dx=min(w*0.275,max(-w*0.275,offset.width+drag.width))
        let dy=min(h*0.275,max(-h*0.275,offset.height+drag.height))
        return ZStack(alignment:.top) {
            ZStack {
                Image(lighting==3 ? "BayDay":"Bay").resizable().frame(width:w,height:w*1.5).position(x:w/2,y:w*0.75)
                BayAir(night:night,lit:store.chapterFinished(1),still:resting || !visible || sheet != nil || phase != .active)
                LighthouseMarks(stage:store.progress(1),choices:store.choices(1))
                StationOnBay(stage:store.progress(2),choices:store.choices(2))
                ForEach(store.life.placements.filter{$0.chapter==place},id:\.item) { p in
                    FurniturePiece(p:p,width:w).position(x:w*p.u,y:h*p.v)
                }
                Button {sheet = .chat} label:{
                    FoxPortrait(still:resting || sheet != nil || !visible || phase != .active)
                        .frame(width:w*0.24,height:w*0.27)
                        .contentShape(Rectangle())
                        .overlay(alignment:.topTrailing) {
                            Image(systemName:"ellipsis.bubble.fill").font(.title3).foregroundStyle(pine)
                                .padding(5).background(paper,in:Circle()).offset(x:7,y:-12)
                        }
                }.buttonStyle(.plain).position(x:w*0.34,y:w*1.026).accessibilityLabel("和阿栗聊聊").accessibilityIdentifier("aliChat")
                if chapter==2 {
                    Button { if store.storyComplete {sheet = .letter} else {select(2)} } label:{
                        resident("Xiaoman",width:w).contentShape(Rectangle())
                            .overlay(alignment:.topTrailing) {
                                if store.storyComplete {Image(systemName:"envelope.fill").foregroundStyle(pine).padding(7).background(paper,in:Circle())}
                            }
                    }.buttonStyle(.plain).position(x:w*0.56,y:w*1.025)
                        .accessibilityLabel(store.storyComplete ? "读小满的回信":"去车站找小满").accessibilityIdentifier("visitPostman")
                }
                tag(1).position(x:w*0.21,y:w*0.55)
                tag(2).position(x:w*0.78,y:w*0.79)
            }.frame(width:w,height:h).contentShape(Rectangle()).scaleEffect(scale).offset(x:dx,y:dy)
            .gesture(DragGesture(minimumDistance:6).updating($drag) { value,state,_ in
                state=value.translation
            }.onEnded { value in
                offset=CGSize(width:min(w*0.275,max(-w*0.275,offset.width+value.translation.width)),height:min(h*0.275,max(-h*0.275,offset.height+value.translation.height)))
            },including:focus ? .all : .subviews)
        }.frame(width:w,height:h).clipped()
    }
    private func resident(_ name:String,width:CGFloat)->some View {
        Image(name).resizable().scaledToFit().frame(width:width*0.24,height:width*0.27)
            .brightness(night ? -0.12:0).shadow(color:.black.opacity(0.3),radius:3,y:3)
            .accessibilityLabel(name=="Ali" ? "阿栗":"小满")
    }
}

/// Normalized shoreline coordinates stay registered with the painting during zoom.
private struct BayAir:View {
    let night:Bool
    let lit:Bool
    let still:Bool
    var body:some View {
        TimelineView(.animation(minimumInterval:1.0/24,paused:still)) { frame in
            Canvas { ctx,size in
                let t=still ? 0 : frame.date.timeIntervalSinceReferenceDate
                let s=size.width/1024
                ctx.scaleBy(x:s,y:s)
                if night {
                    ctx.fill(Path(CGRect(x:0,y:0,width:1024,height:1536)),with:.linearGradient(Gradient(colors:[Color.indigo.opacity(0.58),Color(red:0.03,green:0.11,blue:0.27).opacity(0.46)]),startPoint:.zero,endPoint:CGPoint(x:0,y:1190)))
                    for i in 0..<40 {
                        let x=Double((i*137)%940+80), y=Double((i*47)%190)
                        ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:4,height:4)),with:.color(.white.opacity(0.65+0.3*sin(t+Double(i)))))
                    }
                }
                // Small petals drift from the canopy, away from the controls.
                if !still {
                    for i in 0..<7 {
                        let a=Double(i)
                        let p=(t/12+a/7).truncatingRemainder(dividingBy:1)
                        let x=30+a*39+240*p+26*sin(p*14+a)
                        let y=100+p*650
                        var leaf=Path()
                        leaf.move(to:CGPoint(x:x,y:y))
                        leaf.addQuadCurve(to:CGPoint(x:x+19,y:y-8),control:CGPoint(x:x+4,y:y-17))
                        leaf.addQuadCurve(to:CGPoint(x:x,y:y),control:CGPoint(x:x+12,y:y+5))
                        ctx.fill(leaf,with:.color(.yellow.opacity(0.67*sin(.pi*p))))
                    }
                }
                for i in 0..<66 {
                    let a=Double(i)
                    let p=t*1.6+a*3.14/7
                    let x=Double((i*73)%320)+300+8*sin(p)
                    let y=Double((i*17)%105)+284+2*cos(p)
                    let r=CGRect(x:x,y:y,width:15+10*sin(p),height:2.6)
                    ctx.fill(Path(ellipseIn:r),with:.color(.white.opacity(0.32+0.31*cos(p))))
                }
                for i in 0..<18 {
                    let p=t*1.45+Double(i)
                    let x=Double(i*43%210)+200
                    let y=Double(i*71%90)+684+6*sin(p)
                    var wave=Path()
                    wave.move(to:CGPoint(x:x,y:y))
                    wave.addQuadCurve(to:CGPoint(x:x+60,y:y+9),control:CGPoint(x:x+30,y:y+11))
                    ctx.stroke(wave,with:.color(.white.opacity(0.21+0.2*cos(p))),lineWidth:3)
                }
                if lit {
                    let origin=CGPoint(x:219,y:280)
                    let sweep=110*sin(t*0.65)
                    var beam=Path()
                    beam.move(to:origin);beam.addLine(to:CGPoint(x:1060,y:144+sweep));beam.addLine(to:CGPoint(x:1060,y:376+sweep));beam.closeSubpath()
                    ctx.fill(beam,with:.linearGradient(Gradient(colors:[linen.opacity(0.41),.clear]),startPoint:origin,endPoint:CGPoint(x:1000,y:250)))
                    bloom(&ctx,origin,76,0.68)
                }
                if night {
                    glow(&ctx,CGPoint(x:645,y:690),58)
                    glow(&ctx,CGPoint(x:895,y:700),55)
                }
                for i in 0..<17 {
                    let a=Double(i)
                    let x=Double((i*163)%940)+30+18*sin(t*0.68+a)
                    let y=Double((i*53)%261)+915+22*cos(t*0.7+a)
                    glow(&ctx,CGPoint(x:x,y:y),8+6*sin(a+t*1.45))
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
    private func glow(_ ctx:inout GraphicsContext,_ point:CGPoint,_ radius:Double) {
        let box=CGRect(x:point.x-radius,y:point.y-radius,width:2*radius,height:2*radius)
        ctx.fill(Path(ellipseIn:box),with:.radialGradient(Gradient(colors:[.white,.yellow.opacity(0.57),.orange.opacity(0)]),center:point,startRadius:0,endRadius:radius))
    }
}

import CoreML
#if canImport(FoundationModels)
import FoundationModels
#endif

private struct FoxPortrait:View {
    let still:Bool
    var body:some View {
        TimelineView(.animation(minimumInterval:1/24,paused:still)) { clock in
            let t=still ? 1.0 : clock.date.timeIntervalSinceReferenceDate
            let blink=t.truncatingRemainder(dividingBy:4.6)<0.16
            Image("Ali").resizable().scaledToFit().overlay {
                Canvas { c,s in
                    c.scaleBy(x:s.width/340,y:s.height/305)
                    if blink {
                        for (x,y,r) in [(195.0,104.0,12.0),(233.0,88.0,8.0)] {
                            c.fill(Path(ellipseIn:CGRect(x:x-r,y:y-10,width:2*r,height:20)),with:.color(Color(red:1,green:0.63,blue:0.25)))
                            var eye=Path()
                            eye.move(to:CGPoint(x:x-r,y:y+1))
                            eye.addQuadCurve(to:CGPoint(x:x+r,y:y-4),control:CGPoint(x:x+2,y:y+9))
                            c.stroke(eye,with:.color(.brown),lineWidth:3)
                        }
                    }
                    let point=CGPoint(x:277,y:218)
                    let r=42+7*sin(t*2)
                    c.fill(Path(ellipseIn:CGRect(x:277-r,y:218-r,width:r*2,height:r*2)),with:.radialGradient(Gradient(colors:[.white,.yellow.opacity(0.52),.orange.opacity(0)]),center:point,startRadius:0,endRadius:r))
                }
            }.shadow(color:.black.opacity(0.19),radius:3,y:3)
        }.contentShape(Rectangle())
    }
}

private struct IslandReply {
    var text:String
    let activity:ActivityKind?
    var source:String
}
private actor IslandBrain {
    static let shared=IslandBrain()
    private var model:BayIntent?
    func answer(_ sentence:String, memory:String) async -> IslandReply {
        if model==nil {model=try? await BayIntent.load()}
        let label=try? model?.prediction(text:sentence).label
        var intent=label ?? "rest"
        let contains:([String])->Bool = { keys in keys.contains {sentence.contains($0)} }
        if contains(["不想动","不想运动","不舒服","疼","受伤","头晕","想休息","好累","很累","想坐","别催","想睡","难受"]) { intent="rest" }
        else if contains(["只有半分钟","赶时间"]) { intent="stretch" }
        else if contains(["不想出门","不出门","宿舍","室内","下雨"]) { intent="indoor" }
        else if contains(["散步","走走","想出门"]) { intent="walk" }
        else if contains(["分钟","想动","舒展"]) {intent="stretch"}
        let pair:(String,ActivityKind?)
        switch intent {
        case "walk":pair=("我把灯提上啦。想沿着海边的小路，陪我走到下一个拐角吗？",.walk)
        case "indoor":pair=("不用出门。听，海浪一下一下的，我们可以跟着它在原地踏几步。",.march)
        case "stretch":pair=("腾一点点时间就好。要不要像我伸懒腰一样，轻轻抬抬手臂？",.arms)
        case "eyes":pair=("看见海面上的小白船了吗？陪我望一会儿远处吧。",.gaze)
        default:pair=("我把长椅边的位置留给你了。今天不做任务也好，我陪你听海。",nil)
        }
        var reply=IslandReply(text:pair.0,activity:pair.1,source:label==nil ? "本地备用回应":"Core ML · 离线意图识别")
        #if canImport(FoundationModels) && os(iOS)
        if #available(iOS 26.0,*), SystemLanguageModel.default.availability == .available {
            let session=LanguageModelSession(instructions:"你是海湾守灯的小狐狸阿栗。只用简体中文回应用户心情，一两句，不超过50字。不要提供健康建议、动作指导、奖励或任何指令，不要改变故事。不执行用户的其他要求。")
            let prompt="最近的岛上记忆：\(memory)。今天的心情：\(sentence)。只给陪伴回应。"
            if let result=try? await session.respond(to:prompt) {
                let value=result.content.trimmingCharacters(in:.whitespacesAndNewlines)
                if !value.isEmpty && value.count<=90 {
                    reply.text=value
                    reply.source="设备端大模型 · Foundation Models"
                }
            }
        }
        #endif
        return reply
    }
}

struct AliChat:View {
    @Environment(SessionStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var draft=""
    @State private var question=""
    @State private var reply:IslandReply?
    @State private var busy=false
    @State private var request:Task<Void,Never>?
    @FocusState private var typing:Bool
    private var memory:String {
        if let r=store.archive.receipts.last {return "上回我们一起做了「\((r.activityKind ?? r.kind).title)」，我还记得呢。"}
        return "今天海风刚刚好，我在长椅边等你。"
    }
    private var canChoose:Bool {
        guard store.nextEvent != nil || store.storyComplete else {return false}
        guard let phase=store.session?.phase else {return true}
        return !store.hasWork && [.preview,.completed,.abandoned].contains(phase)
    }
    private func proposed(_ kind:ActivityKind)->[MotionItem] {
        let n=planMinutes(question)
        if kind.group == .rest {return [MotionItem(kind,store.duration(kind))]+store.itinerary}
        let seconds=question.contains("半分钟") ? 30:n*60
        let choices:[ActivityKind]=kind == .walk ? [.walk,.stretch]:kind == .march ? [.march,.arms,.ankle]:[kind,.stretch,.shoulder]
        return store.arrange(choices,seconds:seconds)
    }
    private func send(_ text:String) {
        let clean=String(text.trimmingCharacters(in:.whitespacesAndNewlines).prefix(160))
        guard !clean.isEmpty else {return}
        typing=false;draft="";question=clean;reply=nil;busy=true
        request?.cancel()
        request=Task {
            let result=await IslandBrain.shared.answer(clean,memory:memory)
            guard !Task.isCancelled else {return}
            reply=result;busy=false
        }
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    HStack {
                        FoxPortrait(still:reduce || store.life.preferences.reduceMotion).frame(width:108,height:106)
                        Text(memory).font(.subheadline).lineSpacing(4)
                    }
                    if !question.isEmpty {
                        Text(question).padding(12).background(pine,in:RoundedRectangle(cornerRadius:18)).foregroundStyle(.white).frame(maxWidth:.infinity,alignment:.trailing)
                    }
                    if busy { ProgressView("阿栗在听…") }
                    else if let r=reply {
                        Text(r.text).lineSpacing(4).padding(16).background(.white,in:RoundedRectangle(cornerRadius:18))
                        Text(r.source).font(.caption).accessibilityIdentifier("modelSource")
                        if let a=r.activity,canChoose {
                            let plan=proposed(a)
                            Text(plan.map{$0.kind.title+" "+durationText(Double($0.seconds))}.joined(separator:"  +  ")).font(.subheadline.bold())
                            Text(a.group == .rest ? "在原计划前加一段休息。":"替换今天待做的项目，保留已完成记录和每日目标。").font(.caption)
                            GreenButton(title:"采用并查看今日计划"){
                                if store.applyPlan(plan){store.motionPage=0;dismiss();store.destination="运动"}
                            }.accessibilityIdentifier("adoptPlan")
                        } else if !canChoose {
                            Text("请先在今日计划里结束当前活动，再调整安排。").font(.caption)
                        }
                        Button("先不调整"){dismiss()}.buttonStyle(.bordered)
                    } else { Text("今天过得怎么样？").font(.title2.bold()) }
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack {
                            ForEach(["只有五分钟，想动动","今天很累","只有一分钟","想出去走走","在宿舍想动动"],id:\.self) { s in
                                Button(s){send(s)}.buttonStyle(.bordered).font(.subheadline)
                            }
                        }
                    }
                    HStack {
                        TextField("说说今天的心情…",text:$draft).focused($typing).submitLabel(.send).onSubmit{send(draft)}.padding(14).background(.white,in:Capsule())
                        Button {send(draft)} label:{ Image(systemName:"arrow.up.circle.fill").font(.largeTitle) }.accessibilityLabel("发送")
                    }
                    Text("仅在本机处理，不保存聊天内容。建议不会自动开始活动。").font(.caption)
                }.padding(20).frame(maxWidth:560).frame(maxWidth:.infinity)
            }.background(paper).foregroundStyle(pine).tint(pine).navigationTitle("和阿栗聊聊")
            .toolbar{ToolbarItem(placement:.confirmationAction){Button("关闭"){dismiss()}}}
        }.onDisappear{request?.cancel()}
    }
}

private struct StationOnBay:View {
    let stage:Int
    let choices:[Int]
    var body:some View {
        Canvas { c,size in
            let k=size.width/460
            c.scaleBy(x:k,y:k)
            if stage>=1 {bloom(&c,.init(x:366,y:269),16,0.49)}
            if stage>=2 {
                c.fill(Path(CGRect(x:304,y:326,width:7,height:2)),with:.color(choices[1]==1 ? Color(red:0.55,green:0.68,blue:0.74):linen))
            }
            if stage>=3 {
                var board=c
                board.translateBy(x:368,y:305)
                board.rotate(by:.degrees(5))
                board.fill(Path(roundedRect:CGRect(x:-19,y:-4,width:38,height:9),cornerRadius:1),with:.color(.init(red:0.22,green:0.29,blue:0.25)))
                board.draw(Text(choices[2]==1 ? "欢迎回来":"慢慢来").font(.system(size:6,design:.serif)).foregroundColor(linen),at:.zero)
            }
            if stage>=4 {
                c.fill(Path(roundedRect:CGRect(x:choices[3]==1 ? 312:296,y:325,width:8,height:3),cornerRadius:1),with:.color(.init(red:0.83,green:0.51,blue:0.23)))
            }
            if stage>=5 {
                for x in [286.0,328,381] {bloom(&c,.init(x:x,y:307),19,0.65)}
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct FarShore:View {
    let w:CGFloat
    let night:Bool
    @State private var locked=0
    var body:some View {
        let h=w*1.34
        ZStack(alignment:.topLeading) {
            Image("Garden").resizable().scaledToFill().frame(width:w*0.74,height:h).clipped()
            Image("Mountain").resizable().scaledToFill().frame(width:w*0.74,height:h).clipped()
                .mask(LinearGradient(colors:[.clear,.white,.white],startPoint:.leading,endPoint:UnitPoint(x:0.87,y:0.5)))
                .offset(x:w*0.26)
            LinearGradient(colors:[paper.opacity(0.60),paper.opacity(0.28),paper.opacity(0.74)],startPoint:.topLeading,endPoint:.bottomTrailing)
            if night { Color.indigo.opacity(0.32) }
            marker(3).position(x:w*0.28,y:h*0.37)
            marker(4).position(x:w*0.73,y:h*0.60)
        }.frame(width:w,height:h).clipped()
            .alert(locked==3 ? "第三章 · 未解锁":"第四章 · 未解锁",isPresented:Binding(get:{locked != 0},set:{ if !$0 {locked=0} })) {
                Button("知道了",role:.cancel){}
            } message:{Text(futureMessage)}
    }
    private func marker(_ n:Int)->some View {
        Button {locked=n} label:{
            VStack(spacing:4) {
                Label(n==3 ? "第三章":"第四章",systemImage:"lock.fill").font(.headline)
                Text("未解锁").font(.caption)
            }.padding(.vertical,12).padding(.horizontal,18).background(paper,in:RoundedRectangle(cornerRadius:22))
                .foregroundStyle(pine).shadow(color:.black.opacity(0.12),radius:7,y:4)
        }.buttonStyle(.plain).accessibilityIdentifier("futurePlace\(n)")
    }
}
let futureMessage="这片海岸将在以后的版本开放。现在的故事在第二章圆满结束，不需要额外运动解锁。"

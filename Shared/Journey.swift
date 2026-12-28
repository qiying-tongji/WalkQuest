import SwiftUI

extension ActivityKind {
    var journeyName:String {
        switch self {
        case .walk,.timed: "沿岸拾光"
        case .march: "开往海边的列车"
        case .arms: "把灯送到塔窗"
        case .gaze: "海天交界的一点光"
        case .eyesRest: "听一会儿潮声"
        case .squat: "沙滩上的星星"
        case .shoulder: "让海风吹过肩头"
        case .ankle: "长椅边的萤火"
        case .stretch: "迎着风伸个懒腰"
        }
    }
    func message(_ p:Double)->String {
        let words:[String]
        switch self {
        case .march: words=["小火车要出发了。我们慢慢走，不赶车。","听，车轮转起来了。","前面就是海边的站台了。","车停稳了，窗边的座位给你留着。"]
        case .walk,.timed: words=["从车站出发，沿着海岸找一找灯塔吧。","拐过这道弯，海风就来了。","看，灯塔下面的小路亮了。","沿途的光，把回去的路连起来了。"]
        case .arms: words=["这盏小灯很轻。我们一起送它上去吧。","小灯正一点点升起来。","塔窗就在前面，已经能看见倒影了。","灯到了窗边，海面也亮了一点。"]
        case .eyesRest: words=["我在这里。你可以暂时放下屏幕。","不急，听听身边的声音。","风小了，我还在。","这一小会儿，留给你自己。"]
        default: words=["我把提灯放在长椅旁，你按自己的节奏来。","草丛里，第一点萤火亮了。","萤火慢慢聚到我们身边了。","我们一起看见了这一小片星光。"]
        }
        return words[p>=1 ? 3:p>=0.68 ? 2:p>=0.34 ? 1:0]
    }
}

// The painted landmarks and moving objects share the same 1 × 1.5 canvas.
struct JourneyScene:View,Animatable {
    @Environment(SessionStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("bayLighting") private var weather=0
    let kind:ActivityKind
    nonisolated var progress:Double
    nonisolated var elapsed:Double=0
    nonisolated var animatableData:AnimatablePair<Double,Double> {
        get { .init(progress,elapsed) }
        set { progress=newValue.first;elapsed=newValue.second }
    }
    var still:Bool { reduced || store.life.preferences.reduceMotion }
    private var light:Int {
        let hour=Calendar.current.component(.hour,from:Date())
        return weather != 0 ? weather : (6..<17).contains(hour) ? 3 : (17..<19).contains(hour) ? 1:2
    }
    private var art:String {
        switch kind {
        case .march:return "Station"
        case .arms:return "IslandBase"
        default:return light==3 ? "BayDay":"Bay"
        }
    }
    private var top:Double {
        switch kind {case .march:return 0.425;case .arms:return 0;case .walk,.timed:return 0.15;default:return 0.62}
    }
    var body:some View {
        GeometryReader { g in
            let w=g.size.width
            ZStack(alignment:.bottomLeading) {
                Image(art).resizable().frame(width:w,height:w*1.5)
                    .offset(y:-top*w).frame(width:w,height:g.size.height,alignment:.top)
                    .overlay(Color.indigo.opacity(light==2 ? 0.38:0))
                Canvas { ctx,_ in
                    ctx.scaleBy(x:w/400,y:w/400)
                    draw(&ctx)
                }
                let friend=store.currentChapter.id==2 ? "Xiaoman":"Ali"
                Image(friend).resizable().scaledToFit().frame(width:w*0.23,height:w*0.24)
                    .shadow(color:.black.opacity(0.27),radius:4,y:2).padding(.leading,w*0.04).padding(.bottom,6)
            }.frame(width:w,height:g.size.height).clipped()
        }.aspectRatio(400/286.0,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:24))
        .accessibilityElement(children:.ignore).accessibilityLabel("\(kind.journeyName)，计时进度 \(Int(progress*100))%")
    }
    private func glow(_ context:inout GraphicsContext,_ x:Double,_ y:Double,_ radius:Double) {
        let rect=CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius)
        context.fill(Path(ellipseIn:rect),with:.radialGradient(Gradient(colors:[.white,.yellow.opacity(0.94),.orange.opacity(0.48),.clear]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:radius))
    }
    private func draw(_ c:inout GraphicsContext) {
        let p=still ? floor(progress*5)/5 : progress
        let time=still ? 0:elapsed
        switch kind {
        case .walk,.timed:
            let route:[CGPoint]=[.init(x:296,y:239),.init(x:233,y:228),.init(x:216,y:211),.init(x:195,y:195),.init(x:146,y:175),.init(x:157,y:158),.init(x:99,y:138)]
            let index=min(5,Int(p*6)), fraction=p*6-Double(index)
            let a=route[index], b=route[index+1]
            let x=a.x+(b.x-a.x)*fraction, y=a.y+(b.y-a.y)*fraction
            var path=Path();path.addLines(route)
            c.stroke(path,with:.color(.white.opacity(0.9)),style:StrokeStyle(lineWidth:2.5,lineCap:.round,dash:[2,6]))
            var trail=Path();trail.addLines(Array(route.prefix(index+1))+[CGPoint(x:x,y:y)])
            c.stroke(trail,with:.color(.orange),lineWidth:4)
            for (i,point) in route.enumerated() where Double(i)<=p*6 {glow(&c,point.x,point.y,12)}
            glow(&c,x,y,24+3*sin(time*3))
            c.draw(Text("✦").font(.system(size:23)).foregroundColor(.white),at:CGPoint(x:x,y:y-9))
        case .arms:
            let x=145+151*p+24*sin(p*6.28),y=232-155*p
            var thread=Path()
            thread.move(to:CGPoint(x:145,y:232))
            for i in 1...60 {
                let f=Double(i)/60
                thread.addLine(to:CGPoint(x:145+151*f+24*sin(f*6.28),y:232-155*f))
            }
            c.stroke(thread,with:.color(.white.opacity(0.88)),style:StrokeStyle(lineWidth:2,lineCap:.round,dash:[2,6]))
            for i in 0..<5 where p>=Double(i+1)/5 {
                let f=Double(i+1)/5
                glow(&c,145+151*f+24*sin(f*6.28),232-155*f,15)
            }
            glow(&c,x,y,42+4*cos(2*time))
            c.translateBy(x:x,y:y);c.rotate(by:.degrees(sin(2*time)*6))
            c.draw(Image("LampArt"),in:CGRect(x:-22,y:-42,width:44,height:66))
        case .march:
            c.translateBy(x:0,y:-170)
            HarborTrain.draw(&c,progress:p,seconds:time,arrival:false)
        default:
            for i in 0..<12 {
                let a=Double(i), x=118+a*22, y=178+39*sin(a*0.79)+9*sin(a+time)
                glow(&c,x,y,Double(i+1)<=12*p ? 18+4*cos(a+time):4)
            }
        }
    }
}

struct JourneyTimer:View {
    let session:ActivitySession
    var kind:ActivityKind { session.activityKind ?? session.kind }
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(SessionStore.self) private var motionStore
    private var quiet:Bool { reducedMotion || motionStore.life.preferences.reduceMotion }
    var body:some View {
        let ready=session.phase == .ready
        let paused=session.phase == .paused
        let remaining=Int(ceil(session.remaining))
        VStack(spacing:10) {
            JourneyScene(kind:kind,progress:session.progress,elapsed:session.activeSeconds)
                .animation(session.phase == .active && kind == .march && !quiet ? .linear(duration:0.10):nil,value:session.activeSeconds)
            Text(paused ? "我在这儿等你，想好了再继续。" : session.extraRemaining>0 ? "再留一会儿，海风还在。" : kind.message(session.progress)).font(.subheadline).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
            Text(ready ? "准备 \(Int(ceil(session.preparationRemaining)))" : paused ? "已暂停 · 点击继续" : "正在计时").font(.subheadline.bold()).accessibilityIdentifier("sessionStatus")
            Text(String(format:"%02d:%02d",remaining/60,remaining%60)).font(.system(size:51,weight:.semibold,design:.rounded)).monospacedDigit().accessibilityIdentifier("remainingTime")
            ProgressView(value:session.extraRemaining>0 ? 1-session.extraRemaining/30 : session.progress).tint(.orange)
            HStack {
                Label(kind.title,systemImage:kind.symbol)
                Spacer()
                Text("有效活动 \(Int(session.activeSeconds)) 秒").accessibilityIdentifier("activeSeconds")
            }.font(.caption.bold())
        }
    }
}

// Placement uses the same 1024 × 1536 painting as the island. A receipt
// decides which objects exist. The animation never writes a reward.
struct LighthouseMarks:View {
    let stage:Int
    let choices:[Int]
    var reveal:Double=1
    var time:Double=0
    var beam=false
    func second(_ index:Int)->Bool { choices.indices.contains(index) && choices[index]==1 }
    var body:some View {
        Canvas { c,size in paint(&c,size) }.allowsHitTesting(false).accessibilityHidden(true)
    }
    private func paint(_ c:inout GraphicsContext,_ size:CGSize) {
        let scale=size.width/1024
        c.scaleBy(x:scale,y:scale)
        if stage>=1 {
            let f=stage==1 ? ease(reveal*1.3):1
            var paper=c
            paper.translateBy(x:164,y:1046-12*(1-f))
            paper.rotate(by:.degrees(-10))
            paper.opacity=f
            paper.scaleBy(x:1,y:0.53)
            let envelope=CGRect(x:-28,y:-17,width:56,height:34)
            paper.fill(Path(roundedRect:envelope.offsetBy(dx:1,dy:5),cornerRadius:2),with:.color(walnut.opacity(0.54)))
            paper.fill(Path(roundedRect:envelope,cornerRadius:2),with:.linearGradient(Gradient(colors:[linen,.init(red:0.86,green:0.69,blue:0.46)]),startPoint:.init(x:0,y:-16),endPoint:.init(x:0,y:18)))
            var flap=Path();flap.addLines([.init(x:-28,y:-16),.init(x:0,y:4),.init(x:28,y:-16)])
            paper.stroke(flap,with:.color(walnut.opacity(0.6)),lineWidth:1.8)
            paper.fill(Path(ellipseIn:CGRect(x:-5,y:-3,width:10,height:10)),with:.color(.init(red:0.65,green:0.24,blue:0.14)))
            if stage==1 {bloom(&c,.init(x:164,y:1040),96,sin(.pi*reveal)*0.64)}
        }
        if stage>=2 {
            let x:Double=second(1) ? 231:209
            let f=stage==2 ? ease(reveal):1
            let point=CGPoint(x:x,y:279)
            bloom(&c,point,44,f*0.4)
            var glass=c
            glass.clip(to:Path(CGRect(x:x-6,y:270,width:12,height:20)))
            glass.fill(Path(CGRect(x:x-6,y:270,width:12,height:20)),with:.color(linen.opacity(f*0.52)))
            let d=36*f-21
            var shine=Path();shine.addLines([.init(x:x+d-7,y:291),.init(x:x+d+8,y:269)])
            glass.stroke(shine,with:.color(linen.opacity(0.91)),lineWidth:5)
        }
        if stage>=3 { pennant(&c) }
        if stage>=4 {
            let posts:[CGPoint]=second(3) ? [.init(x:331,y:526),.init(x:381,y:597),.init(x:510,y:653)] : [.init(x:276,y:514),.init(x:353,y:618),.init(x:486,y:692)]
            for (i,p) in posts.enumerated() {
                let f=stage==4 ? ease(reveal*3.6-Double(i)):1
                var lamp=c
                lamp.translateBy(x:p.x,y:p.y)
                lamp.opacity=f
                lamp.scaleBy(x:0.76+Double(i)*0.17,y:0.76+Double(i)*0.17)
                lamp.fill(Path(CGRect(x:-2,y:-19,width:4,height:20)),with:.color(walnut))
                lamp.fill(Path(roundedRect:CGRect(x:-6,y:-31,width:12,height:15),cornerRadius:2),with:.color(walnut))
                lamp.fill(Path(CGRect(x:-4,y:-29,width:8,height:11)),with:.color(linen))
                var cap=Path();cap.addLines([.init(x:-9,y:-30),.init(x:0,y:-37),.init(x:9,y:-30)])
                lamp.fill(cap,with:.color(walnut))
                bloom(&lamp,.init(x:0,y:-24),40,0.73)
                bloom(&lamp,.zero,23,0.38)
            }
        }
        if stage==5 && beam {
            let at=CGPoint(x:218,y:278)
            let f=ease((reveal-0.28)/0.45)
            for i in 0..<5 {
                let a=Double(i)*1.2566+reveal*3
                let r=142*(1-ease(reveal*2))
                bloom(&c,.init(x:at.x+cos(a)*r,y:at.y+sin(a)*r),15,0.84*(1-f))
            }
            let end=CGPoint(x:1000,y:510-260*ease((reveal-0.4)/0.6))
            for i in 0..<14 {
                let spread=Double(i)*8+16
                var cone=Path()
                cone.addLines([at,.init(x:end.x,y:end.y-spread),.init(x:end.x,y:end.y+spread)])
                c.fill(cone,with:.linearGradient(Gradient(colors:[linen.opacity(f*0.068),honey.opacity(0)]),startPoint:at,endPoint:end))
            }
            bloom(&c,at,112,f*0.8)
            bloom(&c,at,30,f)
        }
    }

    private func pennant(_ c:inout GraphicsContext) {
        // The mast seats in the outside corner of the lantern gallery.
        let pole=CGRect(x:252,y:207,width:3.4,height:98)
        c.fill(Path(pole),with:.linearGradient(Gradient(colors:[linen,walnut]),startPoint:.init(x:252,y:0),endPoint:.init(x:255,y:0)))
        c.fill(Path(ellipseIn:CGRect(x:250,y:202,width:7,height:7)),with:.color(.init(red:0.72,green:0.49,blue:0.24)))
        let f=stage==3 ? ease(reveal*1.28):1
        let phase=stage==3 ? time*Double.pi*2.5:0
        let blue=second(2)
        let shade=blue ? Color(red:0.22,green:0.34,blue:0.40):Color(red:0.63,green:0.31,blue:0.11)
        let sun=blue ? Color(red:0.47,green:0.69,blue:0.72):Color(red:0.97,green:0.73,blue:0.33)
        func edge(_ t:Double,_ bottom:Bool)->CGPoint {
            let wind=sin(t*7-phase)*t*5+sin(t*4)*3
            return .init(x:255+t*(42+24*f),y:215+53*(1-f)+t*11+wind+(bottom ? 29-26*t:0))
        }
        var cloth=Path()
        for j in 0...40 {
            let t=Double(j)/40
            if j==0 {cloth.move(to:edge(t,false))} else {cloth.addLine(to:edge(t,false))}
        }
        for j in (0...40).reversed() {cloth.addLine(to:edge(Double(j)/40,true))}
        cloth.closeSubpath()
        c.fill(cloth,with:.linearGradient(Gradient(colors:[shade,sun,shade,sun,sun]),startPoint:edge(0,false),endPoint:edge(1,false)))
        c.stroke(cloth,with:.color(walnut.opacity(0.46)),lineWidth:1.3)
        var trim=c;trim.clip(to:cloth)
        for i in 0..<94 {
            let a=Double(i)
            let point=edge(a/94,false)
            trim.fill(Path(CGRect(x:point.x,y:point.y+Double(i*13%22),width:3,height:0.85)),with:.color(linen.opacity(0.16)))
        }
        for x in [262.0,267.0] {
            trim.fill(Path(CGRect(x:x,y:200,width:2,height:105)),with:.color(linen.opacity(0.72)))
        }
    }
}

struct BayPainting:View {
    let stage:Int
    let choices:[Int]
    var f=1.0
    var seconds=0.0
    var body:some View {
        GeometryReader { g in
            let w=g.size.width,h=g.size.height
            let zoom:Double=stage==1 ? 1.54:stage==2 || stage==3 ? 2.06:stage==4 ? 1.39:1
            let width=max(w*zoom,h/1.5)
            let focusY:Double=stage==1 ? 1038:stage==2 || stage==3 ? 272:stage==4 ? 564:395
            let top=min(width*1.5-h,max(0,width*focusY/1024-h*0.5))
            Image("Bay").resizable().frame(width:width,height:width*1.5)
                .overlay(Color(red:0.12,green:0.14,blue:0.31).opacity(stage==5 ? 0.44:stage==4 ? 0.23:0))
                .overlay(LighthouseMarks(stage:stage,choices:choices,reveal:f,time:seconds,beam:true))
                .offset(y:-top).frame(width:w,height:h,alignment:.topLeading).clipped()
        }
    }
}

struct LighthousePostcard:View {
    @Environment(SessionStore.self) private var sessions
    @Environment(\.accessibilityReduceMotion) private var reduce
    let stage:Int
    var perform=false
    @State private var began=Date()
    @State private var finished=false
    private var animating:Bool { perform && !finished && !reduce && !sessions.life.preferences.reduceMotion }
    private var duration:Double { stage==5 ? 6:2.4 }
    var body:some View {
        TimelineView(.animation(minimumInterval:1/30,paused:!animating)) { frame in
            let t=animating ? max(0,frame.date.timeIntervalSince(began)):duration
            let f=min(1,t/duration)
            BayPainting(stage:stage,choices:sessions.choices(1),f:f,seconds:t)
                .overlay(alignment:.bottomTrailing) {
                    if stage==1 || stage==5 {
                        HStack(spacing:0) {
                            Image("Ali").resizable().scaledToFit()
                            if stage==5 {
                                Image("Xiaoman").resizable().scaledToFit().opacity(ease(5*f-4))
                            }
                        }.frame(height:stage==5 ? 94:64).shadow(color:.black.opacity(0.22),radius:3,y:2)
                         .padding(.trailing,10).offset(y:stage==5 ? 34:-8)
                    }
                }
        }.aspectRatio(1.5,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:22))
        .overlay(alignment:.topLeading){
            if animating {
                Button("跳过演出"){finished=true}.font(.caption.bold()).padding(9).background(.regularMaterial,in:Capsule()).padding(10)
            }
        }
        .accessibilityLabel("灯塔修复进度 \(stage)/5")
        .task(id:stage) {
            began=Date();finished=false
            guard animating else {return}
            try? await Task.sleep(for:.seconds(duration))
            if !Task.isCancelled {finished=true}
        }
    }
}

struct FirstLetter:View {
    var text:String
    var heading="海边的来信"
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Label(heading,systemImage:"envelope.open").font(.headline)
                Spacer()
                Image(systemName:"sun.horizon").font(.title2).foregroundStyle(.orange)
            }
            Divider()
            Text(text).font(.system(.body,design:.serif)).lineSpacing(8).fixedSize(horizontal:false,vertical:true)
        }.padding(18).background(Color(red:1,green:0.94,blue:0.78),in:RoundedRectangle(cornerRadius:15))
        .overlay(RoundedRectangle(cornerRadius:12).inset(by:6).stroke(.brown.opacity(0.25),style:StrokeStyle(lineWidth:1,dash:[5,3])))
    }
}

struct StationTicket:View {
    @Environment(SessionStore.self) private var store
    var body:some View {
        let blue=store.choice("C02E02")==1
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:7) {
                Text("微光岛  ·  站台票").font(.caption.bold()).tracking(2)
                Label("灯塔   →   海湾站",systemImage:"tram.fill").font(.headline)
                Text("凭票可在海边无限次停留").font(.caption)
            }
            Spacer()
            Divider()
            VStack { Image(systemName:"envelope.badge").font(.title2);Text("02 / 05").font(.caption.monospacedDigit()) }
        }.padding(16).foregroundStyle(Color(red:0.18,green:0.27,blue:0.22))
        .background(blue ? Color(red:0.78,green:0.89,blue:0.91):Color(red:1,green:0.88,blue:0.68),in:RoundedRectangle(cornerRadius:14))
        .overlay(RoundedRectangle(cornerRadius:12).inset(by:5).stroke(.brown.opacity(0.5),style:StrokeStyle(lineWidth:1,dash:[4,3])))
        .accessibilityIdentifier("stationTicket")
    }
}

struct StationPostcard:View {
    @Environment(SessionStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduce
    let stage:Int
    var perform=false
    @State private var start=Date()
    @State private var stopped=false
    private var duration:Double {stage==5 ? 6.5:2.6}
    private var animated:Bool {perform && !stopped && !reduce && !store.life.preferences.reduceMotion}
    var body:some View {
        TimelineView(.animation(minimumInterval:1/30,paused:!animated)) { clock in
            let t=animated ? min(1,max(0,clock.date.timeIntervalSince(start)/duration)):1
            StationPainting(stage:stage,choices:store.choices(2),t:t)
        }.aspectRatio(1.41,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:22))
        .overlay(alignment:.topLeading) {
            if animated { Button("跳过演出"){stopped=true}.font(.caption.bold()).padding(9).background(.regularMaterial,in:Capsule()).padding(10) }
        }.task(id:stage) {
            stopped=false;start=Date()
            guard animated else {return}
            try? await Task.sleep(for:.seconds(duration))
            if !Task.isCancelled {stopped=true}
        }
    }
}

// Station art is registered in a 400 × 600 coordinate space. Exports use the
// same renderer at t=1 so replaying or skipping cannot change the keepsake.
struct StationPainting:View {
    let stage:Int
    let choices:[Int]
    var t:Double=1
    private func alt(_ n:Int)->Bool {choices.indices.contains(n) && choices[n]==1}
    private func reveal(_ n:Int)->Double {stage>n ? 1 : stage<n ? 0:t}
    var body:some View {
        GeometryReader { frame in
            let w=frame.size.width,h=frame.size.height
            let zoom:Double=stage==1 ? 1.68:stage==2 || stage==4 ? 1.48:1
            let scale=max(w*zoom/400,h/600)
            let left=max(0,min(400-w/scale,(zoom>1 ? 267:200)-w/scale*0.5))
            let top=max(0,min(600-h/scale, (stage==1 ? 96:stage==0 ? 185:stage==5 ? 312:stage==3 ? 260:270)-h/scale*0.50))
            ZStack(alignment:.topLeading) {
                Image("Station").resizable().frame(width:400*scale,height:600*scale)
                    .overlay(Color(red:0.19,green:0.16,blue:0.28).opacity(stage==5 ? 0.25:0))
                    .overlay { Canvas { c,_ in c.scaleBy(x:scale,y:scale);paint(&c) } }
                    .offset(x:-left*scale,y:-top*scale)
                if stage==5 || (stage==3 && h>w*0.63) {
                HStack(alignment:.bottom,spacing:0) {
                    if stage>=4 {
                        Image("Ali").resizable().scaledToFit().frame(width:w*0.21,height:w*0.23)
                    }
                    Image("Xiaoman").resizable().scaledToFit().frame(width:w*0.23,height:w*0.24)
                }.shadow(radius:2,y:2).position(x:w*(stage>=4 ? 0.23:0.16),y:h-w*0.13)
                }
            }.frame(width:w,height:h,alignment:.topLeading).clipped()
        }.accessibilityElement(children:.ignore).accessibilityLabel("海湾站修复进度 \(stage)/5")
    }
    @MainActor private func paint(_ c:inout GraphicsContext) {
        if stage>=1 {
            // Preserve the hand-painted numerals, bezel and perspective.
            let f=ease(reveal(1))
            var clock=c
            clock.translateBy(x:264,y:95)
            clock.scaleBy(x:0.78,y:1)
            clock.fill(Path(ellipseIn:CGRect(x:-11,y:-11,width:22,height:22)),with:.radialGradient(Gradient(colors:[linen,Color(red:0.88,green:0.72,blue:0.52)]),center:.zero,startRadius:0,endRadius:11))
            bloom(&clock,.zero,31,0.24+0.48*sin(.pi*f))
            for (length,turn) in [(14.0,0.68+1.32*f),(9.0,0.307+0.11*f)] {
                let a=turn*2*Double.pi
                var hand=Path();hand.addLines([.zero,.init(x:length*sin(a),y:-length*cos(a))])
                clock.stroke(hand,with:.color(walnut),style:.init(lineWidth:1.35,lineCap:.round))
            }
            clock.fill(Path(ellipseIn:CGRect(x:-1.7,y:-1.7,width:3.4,height:3.4)),with:.color(walnut))
        }
        if stage>=3 {
            var sign=c
            let f=ease(reveal(3))
            sign.opacity=f
            sign.translateBy(x:207,y:211)
            sign.scaleBy(x:0.82,y:0.86)
            sign.concatenate(.init(a:1,b:-0.068,c:0,d:1,tx:0,ty:0))
            for x in [-29.0,29.0] {sign.fill(Path(CGRect(x:x,y:-32,width:1.2,height:24)),with:.color(walnut))}
            let board=Path(roundedRect:CGRect(x:-40,y:-10,width:80,height:23),cornerRadius:2)
            sign.fill(board,with:.linearGradient(Gradient(colors:[.init(red:0.23,green:0.31,blue:0.27),.init(red:0.15,green:0.22,blue:0.19)]),startPoint:.init(x:0,y:-10),endPoint:.init(x:0,y:13)))
            sign.stroke(board,with:.color(.init(red:0.74,green:0.55,blue:0.34)),lineWidth:1.5)
            sign.draw(Text(alt(2) ? "欢迎回来":"慢慢来").font(.system(size:9,weight:.medium,design:.serif)).foregroundColor(linen),at:.init(x:0,y:-2))
            sign.draw(Text("海湾站  ·  17:00").font(.system(size:5.4,design:.serif)).foregroundColor(linen),at:.init(x:0,y:7))
            bloom(&sign,.init(x:75*f-37,y:0),25,0.55*sin(.pi*f))
        }
        if stage>=4 {
            // Restore the existing bench slats and add a cushion at the chosen end.
            let f=ease(reveal(4))
            var seat=c
            seat.opacity=f
            seat.translateBy(x:alt(3) ? 322:293,y:285)
            seat.concatenate(.init(a:1,b:0.044,c:-0.23,d:1,tx:0,ty:0))
            seat.fill(Path(roundedRect:CGRect(x:-10,y:-3,width:21,height:6),cornerRadius:2),with:.color(.init(red:0.64,green:0.32,blue:0.19)))
            seat.fill(Path(roundedRect:CGRect(x:-10,y:-4,width:21,height:4),cornerRadius:2),with:.color(.init(red:0.88,green:0.59,blue:0.35)))
            for i in -4...4 {
                seat.fill(Path(CGRect(x:Double(i)*2,y:-3,width:0.6,height:3)),with:.color(linen.opacity(0.33)))
            }
            bloom(&c,.init(x:278+54*f,y:283),39,0.52*sin(.pi*f))
        }
        if stage>=2 {
            let rest:Double=stage>=4 && !alt(3) ? 322:292
            for i in 0..<5 {
                let n=Double(i)
                let f=ease(reveal(2)*1.6-n*0.15)
                var ticket=c
                ticket.opacity=ease(f*4)
                ticket.translateBy(x:rest+n*1.3-116*(1-f),y:285-n*0.57-21*sin(f*Double.pi)+12*(1-f))
                ticket.rotate(by:.degrees(-10+n*4+118*(1-f)))
                ticket.scaleBy(x:1,y:1-0.65*f)
                let card=Path(roundedRect:CGRect(x:-7,y:-4,width:14,height:8),cornerRadius:0.6)
                ticket.fill(card,with:.color(alt(1) ? Color(red:0.61,green:0.76,blue:0.74):linen))
                ticket.stroke(card,with:.color(walnut.opacity(0.72)),lineWidth:0.65)
                ticket.fill(Path(CGRect(x:3,y:-4,width:1.4,height:8)),with:.color(.brown))
            }
        }
        if stage==5 {
            let f=ease((t-0.28)/0.52)
            for p in [CGPoint(x:248,y:217),.init(x:367,y:188)] {
                bloom(&c,p,47,0.67*f)
                bloom(&c,p,6,f)
            }
            for x in [296.0,307,318] {
                c.fill(Path(CGRect(x:x,y:210,width:7,height:38)),with:.color(honey.opacity(0.42*f)))
            }
            bloom(&c,.init(x:308,y:231),48,0.28*f)
            HarborTrain.draw(&c,progress:min(1,t/0.91),seconds:t*6.5,arrival:true)
        }
    }
}

// World coordinates are pixels in the 400 × 600 station painting.
// The visible side rides the near rail. Project the cab end towards
// the far rail, keeping world verticals vertical throughout braking.
private enum HarborTrain {
    // The original large illustration aliases at station scale.
    @MainActor private static let art:Image = {
        guard let image=UIImage(named:"RailArt") else {return Image("RailArt")}
        return Image(uiImage:image.preparingThumbnail(of:.init(width:512,height:342)) ?? image)
    }()
    @MainActor
    static func draw(_ c:inout GraphicsContext,progress:Double,seconds:Double,arrival:Bool) {
        let u=min(1,max(0,progress))
        let distance=arrival ? 347.0:177.0
        // Approach at speed, brake continuously. A practice run starts at rest.
        let remaining=arrival ? (1-u)*(1-u)*(1+0.56*u) : (1-u)*(1-u)*(1+2*u)
        let x=174+distance*remaining
        let y=289.7+0.407*x-0.000085*x*x
        let slope=0.407-0.00017*x
        let k=0.101+x*0.000445
        let sx=k*0.91
        let depth=144*k
        let gold=Color(red:0.98,green:0.78,blue:0.46)
        let dark=Color(red:0.18,green:0.14,blue:0.13)
        // One turn advances the engine by the projected wheel circumference.
        let angle=log(k/(0.101+0.000445*174))/(0.000445*0.91*69)
        var side=c
        side.translateBy(x:x,y:y)
        side.concatenate(.init(a:sx,b:sx*slope,c:0,d:k,tx:0,ty:0))
        side.translateBy(x:-374,y:-432)
        for i in 0..<6 {
            let age=(seconds*0.58+Double(i)/6).truncatingRemainder(dividingBy:1)
            let drift=(arrival ? 340.0:145.0)*age
            let r=34+age*102
            let p=CGPoint(x:161+drift+sin(6*age)*12,y:52-age*300-drift*slope)
            side.fill(Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r)),with:.radialGradient(Gradient(colors:[Color(red:1,green:0.94,blue:0.83).opacity(0.52*(1-age)),.clear]),center:p,startRadius:1,endRadius:r))
        }
        side.fill(Path(ellipseIn:CGRect(x:14,y:354,width:765,height:104)),with:.radialGradient(Gradient(colors:[dark.opacity(0.86),.clear]),center:CGPoint(x:398,y:404),startRadius:38,endRadius:379))
        var back=c
        let edge=286*sx
        back.translateBy(x:x+edge,y:y+edge*slope)
        back.concatenate(.init(a:depth/180,b:-depth/380,c:0,d:k,tx:0,ty:0))
        // Top of the cab closes the two visible faces. Reuse the painted
        // carriage windows and plank seams on the narrow rear facade.
        var roof=Path()
        roof.addLines([.init(x:413,y:79),.init(x:561,y:-38),.init(x:817,y:-32),.init(x:670,y:83)])
        side.fill(roof,with:.linearGradient(Gradient(colors:[Color(red:0.34,green:0.40,blue:0.31),Color(red:0.14,green:0.26,blue:0.22)]),startPoint:.init(x:571,y:-34),endPoint:.init(x:609,y:82)))
        for i in 0..<9 {
            let x=425.0+Double(i)*28
            var rib=Path();rib.addLines([.init(x:x,y:77),.init(x:x+144,y:-32)])
            side.stroke(rib,with:.color(gold.opacity(0.23)),lineWidth:3)
        }
        let wall=Path(roundedRect:CGRect(x:-16,y:-357,width:194,height:314),cornerRadius:9)
        back.fill(wall,with:.color(dark))
        var facade=back
        facade.clip(to:wall)
        facade.draw(art,in:CGRect(x:-423,y:-457,width:643,height:462))
        back.fill(wall,with:.color(dark.opacity(0.27)))
        back.stroke(wall,with:.color(walnut),lineWidth:3)
        let bumper=Path(roundedRect:CGRect(x:-14,y:-143,width:194,height:104),cornerRadius:8)
        back.fill(bumper,with:.linearGradient(Gradient(colors:[walnut,dark,walnut,dark]),startPoint:.init(x:0,y:-143),endPoint:.init(x:0,y:-39)))
        back.fill(Path(CGRect(x:-14,y:-139,width:194,height:5)),with:.color(gold.opacity(0.57)))
        back.fill(Path(roundedRect:CGRect(x:62,y:-89,width:42,height:33),cornerRadius:7),with:.color(dark))
        for x in [29.0,136.0] {
            let lens=Path(ellipseIn:CGRect(x:x-9,y:-116,width:18,height:18))
            back.fill(lens,with:.color(.orange))
            back.stroke(lens,with:.color(walnut),lineWidth:4)
            bloom(&back,.init(x:x,y:-107),38,0.64)
        }
        side.draw(art,in:CGRect(x:0,y:0,width:690,height:460))
        let rust=Color(red:0.57,green:0.22,blue:0.13)
        for axle in [212.0,374.0,531.0] {
            var wheel=side
            wheel.translateBy(x:axle,y:363)
            wheel.rotate(by:.radians(angle))
            let rim=Path(ellipseIn:CGRect(x:-60,y:-60,width:120,height:120))
            wheel.fill(rim,with:.radialGradient(Gradient(colors:[walnut,dark,Color(red:0.36,green:0.20,blue:0.12)]),center:.zero,startRadius:1,endRadius:60))
            wheel.stroke(rim,with:.color(rust),lineWidth:7)
            for _ in 0..<12 {
                wheel.rotate(by:.degrees(30))
                wheel.fill(Path(CGRect(x:-4,y:-60,width:8,height:60)),with:.color(rust))
                wheel.fill(Path(CGRect(x:2,y:-56,width:2,height:43)),with:.color(gold.opacity(0.5)))
            }
            wheel.fill(Path(ellipseIn:CGRect(x:-17,y:-17,width:34,height:34)),with:.color(gold))
            wheel.fill(Path(ellipseIn:CGRect(x:-11,y:-11,width:22,height:22)),with:.color(rust))
        }
        let pin=CGPoint(x:212+24*cos(angle),y:363+24*sin(angle))
        side.fill(Path(roundedRect:CGRect(x:pin.x-7,y:pin.y-6,width:333,height:12),cornerRadius:6),with:.color(gold.opacity(0.81)))
        for offset in [0.0,162.0,319.0] {
            side.fill(Path(ellipseIn:CGRect(x:pin.x+offset-4,y:pin.y-4,width:8,height:8)),with:.color(dark))
        }
        bloom(&side,.init(x:57,y:185),112,0.56)
    }
}

private let honey=Color(red:1,green:0.76,blue:0.39)
let linen=Color(red:1,green:0.93,blue:0.75)
private let walnut=Color(red:0.30,green:0.19,blue:0.12)
func bloom(_ c:inout GraphicsContext,_ p:CGPoint,_ radius:Double,_ amount:Double) {
    guard amount>0 else {return}
    let box=CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)
    c.fill(Path(ellipseIn:box),with:.radialGradient(Gradient(colors:[linen.opacity(amount),honey.opacity(amount*0.56),honey.opacity(0)]),center:p,startRadius:0,endRadius:radius))
}
private func ease(_ v:Double)->Double {
    let x=min(1,max(0,v))
    return x*x*(3-2*x)
}

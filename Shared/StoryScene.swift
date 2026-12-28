import SwiftUI

struct StoryScene: View {
    let chapter: Int
    let stage: Int
    var choices:[Int]=[]
    private func choice(_ index:Int)->Int { choices.indices.contains(index) ? choices[index] : 0 }
    var body: some View { sceneContent.allowsHitTesting(false) }
    @ViewBuilder private var sceneContent:some View {
        if chapter==1 {
            BayPainting(stage:stage,choices:choices)
        } else if chapter==2 {
            StationPainting(stage:stage,choices:choices)
        } else {
            GeometryReader { g in
                ZStack(alignment:.bottomLeading) {
                    // Paint and props share one portrait coordinate space before cropping.
                    // Cropping the shared canvas at its center preserves the setting and prop positions on wide cards.
                    let scale=max(g.size.width/380,g.size.height/570)
                    ZStack {
                        Image(StoryCatalog.chapter(chapter).asset).resizable().frame(width:380,height:570)
                            .saturation(0.62+Double(stage)*0.076)
                        RestorationLayers(chapter:chapter,stage:stage,choices:choices).frame(width:380,height:570)
                    }.frame(width:380,height:570).scaleEffect(scale)
                        .frame(width:g.size.width,height:g.size.height,alignment:.center).clipped()
                    LinearGradient(colors:[.clear,.black.opacity(0.15)],startPoint:.center,endPoint:.bottom)
                    cast(width:g.size.width)
                    HStack(spacing:5) {
                        ForEach(0..<5) { i in Image(systemName:i<stage ? "diamond.fill" : "diamond").font(.caption).foregroundStyle(i<stage ? .yellow : .white) }
                    }.padding(10).background(.black.opacity(0.28),in:Capsule()).padding(12).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topTrailing)
                }.clipped()
            }.accessibilityLabel("\(StoryCatalog.chapter(chapter).place)修复进度\(stage)/5")
        }
    }
    @ViewBuilder private func cast(width:CGFloat)->some View {
        let names:[String] = switch chapter {
        case 2: stage==5 ? ["Ali","Xiaoman"] : ["Xiaoman"]
        case 3: ["Taitai"]
        case 4: ["Xiaoman","Ali"]
        case 5: stage>=2 ? ["Ali","Mianmian"] : ["Ali"]
        default: ["Ali","Xiaoman","Taitai","Mianmian"]
        }
        HStack(alignment:.bottom,spacing:-width*0.035) {
            ForEach(names,id:\.self) { name in
                Image(name).resizable().scaledToFit().frame(width:width*(names.count==4 ? 0.20 : names.count==2 ? 0.27 : 0.34))
            }
        }.padding(.leading,12).padding(.bottom,18)
    }
}

private struct RestorationLayers: View {
    let chapter:Int
    let stage:Int
    let choices:[Int]
    private func selected(_ i:Int)->Bool { choices.indices.contains(i) && choices[i]==1 }
    var body: some View {
        GeometryReader { g in
            ZStack {
                // Restoration props are independent of the painted backdrop and driven only by saved receipts.
                if stage>=5 {
                    RadialGradient(colors:[.yellow.opacity(0.36),.orange.opacity(0.10),.clear],center:.init(x:0.72,y:0.30),startRadius:4,endRadius:g.size.width*0.65)
                }
                switch chapter {
                case 2: station(g.size)
                case 3: garden(g.size)
                case 4: postOffice(g.size)
                case 5: mountain(g.size)
                default: festival(g.size)
                }
            }
        }.allowsHitTesting(false)
    }
    @ViewBuilder private func station(_ size:CGSize)->some View {
        if stage>=1 { prop("clock",size:28).position(x:size.width*0.73,y:size.height*0.16) }
        if stage>=2 { prop("ticket.fill",size:23).rotationEffect(.degrees(-12)).position(x:size.width*0.45,y:size.height*0.60) }
        if stage>=3 {
            Text(selected(2) ? "欢迎回来" : "慢慢来").font(.caption.bold()).padding(7).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:6)).position(x:size.width*0.72,y:size.height*0.45)
        }
        if stage>=4 { prop("chair.lounge.fill",size:38).rotation3DEffect(.degrees(selected(3) ? 180 : 0),axis:(x:0,y:1,z:0)).position(x:size.width*0.74,y:size.height*0.49) }
        if stage>=5 {
            HStack(spacing:3) { ForEach(0..<3) { _ in RoundedRectangle(cornerRadius:5).fill(Color(red:0.32,green:0.43,blue:0.31)).overlay { HStack { Rectangle().fill(.yellow.opacity(0.85));Rectangle().fill(.yellow.opacity(0.85)) }.padding(6) }.frame(width:38,height:29) } }
                .position(x:size.width*0.65,y:size.height*0.62)
        }
    }
    @ViewBuilder private func garden(_ size:CGSize)->some View {
        if stage>=1 { prop("door.left.hand.open",size:26).position(x:size.width*0.7,y:size.height*0.42) }
        if stage>=2 { plant(height:stage>=4 ? 55 : 32,bloom:stage==5).position(x:size.width*0.65,y:size.height*0.64) }
        if stage>=3 { prop("drop.fill",size:23).foregroundStyle(.cyan).position(x:size.width*0.85,y:size.height*0.50) }
        if stage>=4 { prop("leaf.fill",size:25).foregroundStyle(.green).position(x:size.width*0.59,y:size.height*0.53) }
        if stage>=5 { ForEach(0..<3) { i in plant(height:40,bloom:true).position(x:size.width*(0.46+Double(i)*0.14),y:size.height*0.77) } }
    }
    @ViewBuilder private func postOffice(_ size:CGSize)->some View {
        if stage>=1 { prop("envelope.open.fill",size:30).position(x:size.width*0.72,y:size.height*0.43) }
        if stage>=2 { prop("tray.2.fill",size:32).position(x:size.width*0.81,y:size.height*0.66) }
        if stage>=3 { prop(selected(2) ? "leaf.circle.fill" : "water.waves",size:26).position(x:size.width*0.60,y:size.height*0.60) }
        if stage>=4 { prop("lamp.desk.fill",size:35).position(x:size.width*0.60,y:size.height*0.43) }
        if stage>=5 { Text("晚风邮局 · 营业中").font(.caption.bold()).padding(8).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:6)).position(x:size.width*0.69,y:size.height*0.28) }
    }
    @ViewBuilder private func mountain(_ size:CGSize)->some View {
        if stage>=1 { prop("point.bottomleft.forward.to.point.topright.scurvepath",size:36).position(x:size.width*0.69,y:size.height*0.79) }
        if stage>=2 { lamp(size:28).position(x:size.width*0.79,y:size.height*0.56) }
        if stage>=3 { prop("photo.on.rectangle.angled",size:32).position(x:size.width*0.75,y:size.height*0.40) }
        if stage>=4 { prop("chair.lounge.fill",size:40).position(x:size.width*0.61,y:size.height*0.68) }
        if stage>=5 { HStack { ForEach(0..<5) { _ in lamp(size:10) } }.position(x:size.width*0.59,y:size.height*0.48) }
    }
    @ViewBuilder private func festival(_ size:CGSize)->some View {
        if stage>=1 { Text(selected(0) ? "欢迎你慢慢来" : "今晚一起看灯").font(.caption.bold()).padding(8).background(.ultraThinMaterial,in:Capsule()).position(x:size.width*0.54,y:size.height*0.25) }
        if stage>=2 { plant(height:43,bloom:true).position(x:size.width*(selected(1) ? 0.82 : 0.63),y:size.height*0.64) }
        if stage>=3 { HStack(spacing:size.width*0.08) { ForEach(0..<4) { _ in lamp(size:18) } }.position(x:size.width*0.58,y:size.height*0.36) }
        if stage>=4 { Text(selected(3) ? "随时欢迎" : "微光岛").font(.caption.bold()).padding(7).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:6)).position(x:size.width*0.74,y:size.height*0.71) }
        if stage>=5 { HStack(spacing:18) { ForEach(0..<7) { _ in lamp(size:10) } }.position(x:size.width*0.52,y:size.height*0.18) }
    }
    private func prop(_ symbol:String,size:CGFloat)->some View {
        Image(systemName:symbol).font(.system(size:size,weight:.light)).foregroundStyle(Color(red:0.73,green:0.48,blue:0.18)).shadow(color:.yellow.opacity(0.3),radius:4)
    }
    private func lamp(size:CGFloat)->some View {
        Image(systemName:chapter==6 && selected(2) ? "leaf.fill" : "sparkle").font(.system(size:size)).foregroundStyle(.yellow).shadow(color:.orange,radius:8)
    }
    private func plant(height:CGFloat,bloom:Bool)->some View {
        VStack(spacing:0) {
            Image(systemName:bloom ? (selected(4) ? "sun.max.fill" : "camera.macro") : "leaf.fill").font(.system(size:height*0.65)).foregroundStyle(bloom ? .yellow : .green)
            RoundedRectangle(cornerRadius:3).fill(.brown.opacity(0.8)).frame(width:height*0.55,height:height*0.4)
        }
    }
}

struct ResidentsView: View {
    @Environment(SessionStore.self) private var sessions
    private let entries=[("阿栗","Ali","守着灯塔，也学着邀请朋友一起看海。"),("小满","Xiaoman","戴蓝帽的邮差。信可以慢慢送，回家也不必着急。"),("苔苔","Taitai","照看种子的居民，愿意给每一片新叶留一点空隙。"),("眠眠","Mianmian","山路的观察者。看得清下一步，就够继续了。")]
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            Text("岛上的朋友").font(.title2.bold())
            ForEach(entries,id:\.0) { name,asset,description in
                if sessions.residents.contains(name) {
                    HStack(spacing:14) { Image(asset).resizable().scaledToFit().frame(width:64,height:72);VStack(alignment:.leading,spacing:5) { Text(name).font(.headline);Text(description).font(.footnote).foregroundStyle(.secondary) } }
                }
            }
        }
    }
}

struct FreeRoamView: View {
    @Environment(SessionStore.self) private var sessions
    @State private var place=2
    var body: some View {
        VStack(alignment:.leading,spacing:20) {
            Text("海湾的日子还长").font(.title.bold())
            Text("小岛不会因为休息而熄灭。想去哪里，就慢慢看看。").foregroundStyle(.secondary)
            Picker("自由漫游",selection:$place) { ForEach(StoryCatalog.chapters) { Text($0.place).tag($0.id) } }.pickerStyle(.menu)
            LifeScene(chapter:place,stage:sessions.progress(place),choices:sessions.choices(place)).frame(height:330).clipShape(RoundedRectangle(cornerRadius:24))
            Text("两章完成 · 10 件小事 · 2 处修复").font(.headline).accessibilityIdentifier("storyComplete")
            ResidentsView()
        }
    }
}

/// Small permanent story keepsakes, available independently of chapter-end collections.
struct StoryMemoriesView: View {
    @Environment(SessionStore.self) private var sessions
    var body: some View {
        VStack(alignment:.leading,spacing:20) {
            if sessions.oldPhotoUnlocked {
                VStack(alignment:.leading,spacing:14) {
                    Label("旧岛往事 · 树洞里的合照",systemImage:"photo.on.rectangle.angled").font(.headline)
                    HStack(spacing:8) {
                        ForEach(1...3,id:\.self) { chapter in
                            StoryScene(chapter:chapter,stage:5,choices:sessions.choices(chapter)).frame(height:150).clipShape(RoundedRectangle(cornerRadius:10))
                        }
                    }
                    Text("照片里有灯塔、列车和花园。阿栗：原来我们已经把约定做回来了。").lineSpacing(6)
                }.padding(20).background(Color.white.opacity(0.7),in:RoundedRectangle(cornerRadius:22)).accessibilityIdentifier("oldIslandMemory")
            }
            if sessions.futureLetterUnlocked {
                VStack(alignment:.leading,spacing:14) {
                    Label("留给未来的你 · 没有日期的信",systemImage:"envelope.open").font(.headline)
                    Text("\(sessions.choice("C06E04")==1 ? "随时欢迎" : "微光岛")的座位，已经为你留好了。")
                    Text("座位上放着一封新信，没有日期。阿栗：不用约好哪天，有空就来。").lineSpacing(6)
                    Text("——阿栗").frame(maxWidth:.infinity,alignment:.trailing)
                }.padding(20).background(Color.white.opacity(0.7),in:RoundedRectangle(cornerRadius:22)).accessibilityIdentifier("futureLetter")
            }
        }
    }
}

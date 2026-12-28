import SwiftUI

private let lifeCream=Color(red:1,green:0.97,blue:0.91)
private let lifeInk=Color(red:0.26,green:0.36,blue:0.24)

/// Runtime clipping of an original transparent sprite sheet; source pixels remain unchanged.
struct AtlasSprite:View {
    let asset:String
    let column:Int
    let row:Int
    let rows:Int
    var body:some View {
        GeometryReader { g in
            Image(asset).resizable().frame(width:g.size.width*2,height:g.size.height*CGFloat(rows))
                .offset(x:-CGFloat(column)*g.size.width,y:-CGFloat(row)*g.size.height)
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}
struct DecorationSprite:View {
    let item:DecorationItem
    var body:some View { AtlasSprite(asset:"DecorationsAtlas",column:item.index%2,row:item.index/2,rows:5).aspectRatio(5.0/3,contentMode:.fit) }
}
struct PlantSprite:View {
    let plant:GardenPlant
    var body:some View { AtlasSprite(asset:"PlantsAtlas",column:plant.species.column,row:plant.stage,rows:4).aspectRatio(4.0/3,contentMode:.fit) }
}
struct LifeScene:View {
    @Environment(SessionStore.self) private var sessions
    let chapter:Int
    let stage:Int
    var choices:[Int]=[]
    var preview:[DecorationPlacement]?
    var body:some View {
        StoryScene(chapter:chapter,stage:stage,choices:choices)
            .overlay(alignment:.bottomTrailing) {
                GeometryReader { g in
                    ForEach((preview ?? sessions.life.placements).filter{$0.chapter==chapter},id:\.item) { p in
                        FurniturePiece(p:p,width:g.size.width)
                            .position(x:g.size.width*p.u,y:g.size.height*p.v)
                    }
                }.allowsHitTesting(false)
            }
            .overlay(alignment:.bottomTrailing) {
                if chapter==3 {
                    HStack(spacing:2) { ForEach(sessions.life.plants.sorted{$0.id<$1.id}) { p in PlantSprite(plant:p).frame(width:65) } }.padding(.bottom,35).padding(.trailing,12).allowsHitTesting(false)
                }
            }.allowsHitTesting(false)
    }
}

struct GardenView:View {
    @Environment(SessionStore.self) private var sessions
    @Environment(\.dismiss) private var dismiss
    @State private var species:FlowerSpecies = .daisy
    @State private var replacement:Int?
    @State private var status="播种免费。只累计本人确认过的活动日，休息不会倒退。"
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:22) {
                    LifeScene(chapter:3,stage:sessions.progress(3),choices:sessions.choices(3)).frame(height:220).clipShape(RoundedRectangle(cornerRadius:24))
                    Text("留一点空隙，慢慢长").font(.title2.bold())
                    if sessions.gardeningUnlocked {
                        Text("选择下一次播种的花种").font(.headline)
                        HStack(spacing:12) {
                            ForEach(FlowerSpecies.allCases) { flower in
                                Button { species=flower } label: {
                                    HStack { Image(systemName:species==flower ? "checkmark.circle.fill" : "circle");Text(flower.title) }
                                        .frame(maxWidth:.infinity,minHeight:50)
                                        .background(species==flower ? lifeInk.opacity(0.13) : .white.opacity(0.75),in:RoundedRectangle(cornerRadius:15)).contentShape(Rectangle())
                                }.buttonStyle(.plain).accessibilityLabel(flower.title).accessibilityIdentifier("flower-\(flower.id)")
                            }
                        }
                        ForEach(0..<2) { slot in gardenSlot(slot) }
                        Text("成长示意 · 不改变当前植物").font(.caption).foregroundStyle(.secondary)
                        HStack { ForEach(0..<4) { stage in
                            VStack {
                                PlantSprite(plant:GardenPlant(id:0,species:species,plantedDay:"",activeDays:Set((0..<stage).map{String($0)}))).frame(maxWidth:.infinity)
                                Text(["种子","幼苗","新叶","开花"][stage]).font(.caption)
                            }
                        } }
                        Text("播种后1 / 2 / 3个有效活动日：幼苗 → 新叶 → 开花。播种当天已有确认活动也计入，每天最多长一阶段；植物不产生额外奖励。").font(.footnote).foregroundStyle(.secondary)
                    } else { Label("完成第三章「沉睡的花园」后开放两个种植槽。",systemImage:"lock").accessibilityIdentifier("gardenLocked") }
                    Text(status).font(.subheadline).accessibilityIdentifier("gardenStatus")
                }.padding(24).frame(maxWidth:680).frame(maxWidth:.infinity)
            }.accessibilityIdentifier("gardenScroll").background(lifeCream).foregroundStyle(lifeInk).navigationTitle("苔苔的花园")
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成") { dismiss() }.accessibilityIdentifier("closeGarden") } }
                .confirmationDialog("保留花开，还是种下新的期待？",isPresented:Binding(get:{replacement != nil},set:{if !$0 { replacement=nil }}),titleVisibility:.visible) {
                    Button("免费换种\(species.title)") { if let slot=replacement { sow(slot) };replacement=nil }.accessibilityIdentifier("confirmReplant")
                    Button("保留开花",role:.cancel) { replacement=nil }
                }
        }
    }
    private func sow(_ slot:Int) { status=sessions.sow(species,slot:slot) ? "第\(slot+1)槽已播种\(species.title) · 已存档" : (sessions.errorMessage ?? "未能播种，请重试。") }
    private func gardenSlot(_ slot:Int)->some View {
        let plant=sessions.life.plants.first{$0.id==slot}
        return VStack(alignment:.leading,spacing:14) {
            HStack {
                if let plant { PlantSprite(plant:plant).frame(width:120,height:90) }
                else { Image(systemName:"leaf.circle").font(.system(size:56,weight:.ultraLight)).frame(width:120,height:90) }
                VStack(alignment:.leading,spacing:6) {
                    Text("第\(slot+1)槽 · \(plant?.species.title ?? "等待一粒种子")").font(.headline)
                    Text(plant.map{"\($0.stageTitle) · \($0.activeDays.count)/3个活动日"} ?? "空花盆 · 播种免费").accessibilityIdentifier("plantStage\(slot)")
                }
            }
            if plant == nil || plant?.stage==3 {
                Button(plant == nil ? "在第\(slot+1)槽播种\(species.title)" : "成熟了 · 免费换种") { if plant == nil { sow(slot) } else { replacement=slot } }.buttonStyle(.bordered).controlSize(.large).accessibilityIdentifier("sow\(slot)")
            } else { Text("下一次确认活动，若是新的活动日，就会再长一点。").font(.footnote).foregroundStyle(.secondary) }
        }.padding(20).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.75),in:RoundedRectangle(cornerRadius:22))
    }
}

struct WeeklyLifeView:View {
    @Environment(SessionStore.self) private var sessions
    var body:some View {
        VStack(alignment:.leading,spacing:18) {
            Text("一周的小小回顾").font(.title2.bold())
            Text("\(sessions.weekInterval.start.formatted(date:.abbreviated,time:.omitted))起 · 周一到周日").font(.caption).foregroundStyle(.secondary)
            Text(sessions.weeklyReview).lineSpacing(7).accessibilityIdentifier("weeklyReview")
            Text("本周运动 "+durationText(sessions.weekReceipts.reduce(0){$0+$1.moving})).font(.headline)
        }.padding(22).background(lifeCream,in:RoundedRectangle(cornerRadius:24))
    }
}

struct IslandSettingsView:View {
    @Environment(SessionStore.self) private var sessions
    @Environment(\.dismiss) private var dismiss
    @State private var name=""
    @State private var reduce=false
    @State private var status=""
    @State private var firstClear=false
    @State private var finalClear=false
    var body:some View {
        NavigationStack {
            Form {
                Section("我的小岛") {
                    TextField("岛屿名，最多12字",text:$name).accessibilityIdentifier("islandName")
                    Button { reduce.toggle() } label: {
                        HStack {
                            Text("减少场景动态")
                            Spacer()
                            Text(reduce ? "已开启" : "已关闭").font(.caption).foregroundStyle(.secondary)
                            Image(systemName:reduce ? "checkmark.circle.fill" : "circle")
                        }.frame(minHeight:44).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("减少场景动态，\(reduce ? "已开启" : "已关闭")").accessibilityIdentifier("reduceIslandMotion")
                    Button("保存偏好") { status=sessions.setPreferences(name:name,reduceMotion:reduce) ? "偏好已保存" : (sessions.errorMessage ?? "岛屿名不能为空。") }.accessibilityIdentifier("savePreferences")
                    Text(status).accessibilityIdentifier("preferencesStatus")
                }
                Section("记录与导出") {
                    Text("本地存档 · 两平台各自独立。提醒默认关闭，当前不发送通知。活动音乐可以在准备页切换。").font(.footnote)
                    Text("足迹可生成PDF纪念册；未完成章节会如实标注，导出不会改变进度。").font(.footnote)
                }
                Section("重新开始") {
                    Button("清除全部本地进度",role:.destructive) { firstClear=true }.accessibilityIdentifier("clearProgress")
                    Text("会清除故事、活动、装饰、植物和偏好。需要连续两次确认。").font(.footnote)
                }
            }.accessibilityIdentifier("settingsForm").navigationTitle("小岛设置").toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成") { dismiss() }.accessibilityIdentifier("closeLifeSettings") } }
                .onAppear { name=sessions.life.preferences.islandName;reduce=sessions.life.preferences.reduceMotion }
                .confirmationDialog("清除这台设备上的全部进度？",isPresented:$firstClear,titleVisibility:.visible) {
                    Button("继续清除",role:.destructive) { finalClear=true }.accessibilityIdentifier("continueClear")
                    Button("取消",role:.cancel) {}
                }
                .alert("最后确认：无法在App内撤销",isPresented:$finalClear) {
                    Button("清除全部",role:.destructive) { if sessions.clearAllProgress() { dismiss() } else { status="清除未保存，原进度仍保留。" } }.accessibilityIdentifier("confirmClearAll")
                    Button("保留进度",role:.cancel) {}
                } message: { Text("确定要清除吗？建议先从足迹保存纪念册。") }
        }
    }
}

struct FurniturePiece:View {
    let p:DecorationPlacement
    let width:CGFloat
    var body:some View {
        DecorationSprite(item:p.item).frame(width:width*0.20*p.size)
            .scaleEffect(x:p.flipped==true ? -1:1,y:1)
            .shadow(color:.black.opacity(0.22),radius:2,y:2)
    }
}

struct IslandWorkshop:View {
    @Environment(SessionStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var initial=1
    var lighting=3
    @State private var p=DecorationPlacement(item:.pot,chapter:1,slot:0)
    @State private var status="在画面上拖动，或轻点想放的位置"
    @State private var loaded=false
    private var owned:Bool {store.life.purchases.contains{$0.item==p.item}}
    private var placed:Bool {store.life.placements.contains{$0.item==p.item}}
    private var canSave:Bool { owned || store.balance>=p.item.price }
    private func choose(_ item:DecorationItem,_ chapter:Int) {
        p=store.life.placements.first{$0.item==item} ?? DecorationPlacement(item:item,chapter:chapter,slot:0,x:0.61,y:0.855)
        p.chapter=chapter
        status="拖动或点按画面调整位置，确认后保存"
    }
    private func preview(_ w:CGFloat)->some View {
        let h=w*1.34
        return ZStack(alignment:.topLeading) {
            Image(lighting==3 ? "BayDay":"Bay").resizable().frame(width:w,height:w*1.5).overlay(lighting==2 ? Color.indigo.opacity(0.46):Color.clear)
            ForEach(store.life.placements.filter{$0.chapter==p.chapter && $0.item != p.item},id:\.item) { q in
                FurniturePiece(p:q,width:w).position(x:q.u*w,y:q.v*h)
            }
            Image("Ali").resizable().scaledToFit().frame(width:w*0.24,height:w*0.27).position(x:w*0.34,y:w*1.026)
            if store.chapterFinished(1) { Image("Xiaoman").resizable().scaledToFit().frame(width:w*0.24,height:w*0.27).position(x:w*0.56,y:w*1.025) }
            FurniturePiece(p:p,width:w).overlay(RoundedRectangle(cornerRadius:7).stroke(.white,style:StrokeStyle(lineWidth:2,dash:[4,3])).shadow(radius:1))
                .position(x:w*p.u,y:h*p.v)
        }.frame(width:w,height:h,alignment:.topLeading).clipShape(RoundedRectangle(cornerRadius:20))
            .contentShape(Rectangle()).highPriorityGesture(DragGesture(minimumDistance:0).onChanged { value in
                p.move(value.location.x/w,value.location.y/h);status="正在预览 · 尚未保存"
            }).accessibilityElement(children:.ignore).accessibilityLabel("摆放画布").accessibilityIdentifier("furnitureCanvas")
    }
    var body:some View {
        NavigationStack {
            GeometryReader { proxy in
                let w=max(160,min(proxy.size.width-32,(proxy.size.height-276)/1.34,390))
                ScrollView {
                    VStack(spacing:10) {
                        HStack {
                            Menu {
                                ForEach(StoryCatalog.chapters.filter{store.chapterUnlocked($0.id)}) { c in
                                    Button(c.place){choose(p.item,c.id)}
                                }
                            } label:{Label(StoryCatalog.chapter(p.chapter).place,systemImage:"mappin.circle")}
                            Spacer()
                            Label("\(store.balance) 微光",systemImage:"sparkles")
                        }.font(.subheadline.bold())
                        preview(w)
                        Text(status).font(.caption).accessibilityIdentifier("decorationStatus")
                        HStack {
                            Button { p.flipped = !(p.flipped ?? false);status="正在预览 · 尚未保存" } label:{
                                Label("镜像",systemImage:"arrow.left.and.right.righttriangle.left.righttriangle.right").fixedSize()
                            }.buttonStyle(.bordered).accessibilityIdentifier("mirrorItem")
                            Slider(value:Binding(get:{p.size},set:{p.zoom=$0;p.move(p.u,p.v);status="正在预览 · 尚未保存"}),in:0.55...1.65,step:0.05).accessibilityLabel("家具大小")
                            Text("\(Int((p.size*100).rounded()))%").font(.caption.monospacedDigit())
                            Button("复原"){ choose(p.item,p.chapter) }
                        }.font(.subheadline)
                        ScrollView(.horizontal,showsIndicators:false) {
                            HStack {
                                ForEach(DecorationItem.allCases){ item in
                                    Button { choose(item,p.chapter) } label:{
                                        VStack(spacing:1) {
                                            DecorationSprite(item:item).frame(width:67,height:40)
                                            Text(item.title).font(.caption.bold())
                                            Text(store.life.purchases.contains{$0.item==item} ? "已拥有":"✦ \(item.price)").font(.caption2)
                                        }.padding(5).background(item==p.item ? lifeInk.opacity(0.16):.white,in:RoundedRectangle(cornerRadius:12))
                                    }.buttonStyle(.plain).accessibilityIdentifier("decor-\(item.id)")
                                }
                            }
                        }
                        HStack {
                            if placed {
                                Button("收回"){status=store.removeDecoration(p.item) ? "已收回背包 · 虚线为预览":"收回失败"}.accessibilityIdentifier("removeDecoration")
                            }
                            Button {
                                status=store.storeFurniture(p) ? "\(p.item.title)已保存 · 可继续布置":"未保存，请检查余额或重试"
                            } label:{
                                Text(owned ? "保存\(p.item.title)位置" : canSave ? "购买并摆放 · \(p.item.price) 微光" : "还差 \(p.item.price-store.balance) 微光 · 可预览")
                                    .foregroundStyle(.white).frame(maxWidth:.infinity,minHeight:34)
                            }.buttonStyle(.borderedProminent).disabled(!canSave).accessibilityIdentifier("confirmDecoration")
                        }
                    }.padding(.horizontal,16).padding(.bottom,20).frame(maxWidth:600).frame(maxWidth:.infinity)
                }
            }.background(lifeCream).foregroundStyle(lifeInk).tint(lifeInk)
            .navigationTitle("布置小岛")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar{ToolbarItem(placement:.confirmationAction){ Button("完成"){dismiss()}.accessibilityIdentifier("closeWorkshop") }}
            .onAppear { if !loaded { loaded=true;choose(store.life.placements.first{$0.chapter==initial}?.item ?? .pot,initial) } }
        }
    }
}

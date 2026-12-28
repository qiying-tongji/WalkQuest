import SwiftUI

@main
struct WalkQuestSpatialApp: App {
    @State private var store=EnvironmentStore()
    @State private var sessions=SessionStore()
    @State private var resources=ResourceStore()
    @State private var audio=CompanionAudio()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup(id:"island") {
            SpatialRoot().environment(store).environment(sessions).environment(resources).environment(audio)
                .task(id:phase){
                while phase == .active && !Task.isCancelled {
                    sessions.refreshDay()
                    try? await Task.sleep(for:.seconds(30))
                }
            }
            .task { await resources.load() }
        }.defaultSize(width:1000,height:700)
        WindowGroup("活动陪伴",id:"practice",for:String.self) { _ in
            SpatialPractice().environment(store).environment(sessions).environment(resources).environment(audio)
        } defaultValue: { "current" }
        .defaultSize(width:560,height:650)
        .onChange(of:phase) { _,value in
            if value != .active { sessions.saveForExit();audio.stop() }
            if value == .background { resources.cancel() }
        }
    }
}

private struct SpatialRoot: View {
    @Environment(SessionStore.self) private var sessions
    var body: some View {
        NavigationSplitView {
            List {
                Button { sessions.destination="岛屿" } label: { Label("岛屿",systemImage:"sun.horizon") }
                Button { sessions.destination="运动" } label: { Label("运动",systemImage:"figure.walk") }
                Button { sessions.destination="足迹" } label: { Label("足迹",systemImage:"chart.bar") }
            }.navigationTitle("微光漫游")
        } detail: {
            switch sessions.destination {
            case "运动":AdventureMap()
            case "足迹":FootprintsView()
            default:FoundationHome()
            }
        }
    }
}

private struct SpatialPractice: View {
    @Environment(SessionStore.self) private var sessions
    @Environment(CompanionAudio.self) private var audio
    @Environment(EnvironmentStore.self) private var environment
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.scenePhase) private var phase
    private var activity:ActivityKind { sessions.session?.activityKind ?? sessions.session?.kind ?? .arms }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:22) {
                    Text(sessions.session?.direct==true ? activity.title:sessions.currentStory.title).font(.title2.bold())
                    if let current=sessions.session {
                        switch current.phase {
                        case .completed:
                            if let r=sessions.receipt {
                                MotionSummary(receipt:r)
                                if !r.isDaily {DisclosureGroup("阅读今日故事"){ReceiptDetail(receipt:r)}}
                            }
                            if let item=sessions.itinerary.first {
                                Button("开始下一项 · "+item.kind.title+" "+durationText(Double(item.seconds))){
                                    if sessions.prepareNext(){audio.prepare(sessions.session?.id);sessions.start()}
                                }.buttonStyle(.borderedProminent)
                            }
                            Button("回到今日计划") {sessions.motionPage=0;sessions.destination="运动";close()}
                        case .awaitingConfirmation:
                            JourneyScene(kind:activity,progress:1,elapsed:current.activeSeconds)
                            Text(activity.message(1))
                            Text("已到达本次目标").font(.title.bold())
                            Text("先由你确认，才会保存活动与奖励。")
                            if sessions.willUnlock,let event=sessions.nextEvent {
                                DisclosureGroup("达标故事 · 可选回应"){
                                    Text(event.opening)
                                    Picker("回应",selection:Binding(get:{sessions.session?.choice ?? 0},set:{sessions.selectReply($0)})){
                                        ForEach(0..<2,id:\.self){i in Text(event.choices[i]).tag(i)}
                                    }
                                }
                            }
                            Button("我完成了") { _=sessions.confirm() }.buttonStyle(.borderedProminent).accessibilityIdentifier("confirmPrototype")
                            Button("再留30秒") { sessions.extend();sessions.start() }
                            Button("稍后确认") { close() }
                        default:
                            Text(activity.journeyName).font(.headline)
                            JourneyTimer(session:current)
                            CompanionMusicControls()
                            Button(current.phase == .paused || current.phase == .preview ? "继续" : "暂停") {
                                if current.phase == .paused || current.phase == .preview { sessions.start() } else { sessions.pause() }
                            }.buttonStyle(.borderedProminent).accessibilityIdentifier("pauseResume")
                            Button("放弃本次活动",role:.destructive){sessions.abandon();close()}
                            Text("关闭窗口会暂停，在今日计划点继续即可重新打开。").font(.footnote).foregroundStyle(.secondary)
                        }
                    } else { ContentUnavailableView("尚无活动",systemImage:"leaf",description:Text("请从今日计划开始冒险。")) }
                }.padding(28).frame(maxWidth:.infinity)
            }.id(sessions.session?.phase == .completed ? "result-\(sessions.session?.eventID ?? "")" : "activity")
                .accessibilityIdentifier("practicePanel")
                .navigationTitle("活动陪伴")
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("关闭活动窗口") { close() }.accessibilityIdentifier("closePractice") } }
        }
        .onAppear { environment.practiceVisible=true;audio.update(phase:sessions.session?.phase) }
        .onDisappear { environment.practiceDidClose();sessions.saveForExit();audio.stop() }
        .onChange(of:phase) { _,value in if value != .active { sessions.saveForExit();audio.stop() } }
        .onChange(of:sessions.session?.phase) { _,value in audio.update(phase:value) }
        .alert("未能保存",isPresented:Binding(get:{sessions.errorMessage != nil},set:{if !$0 { sessions.dismissError() }})) {
            Button("重试") { sessions.retrySave() };Button("稍后",role:.cancel) { sessions.dismissError() }
        } message: { Text(sessions.errorMessage ?? "") }
    }
    private func close() { sessions.saveForExit();audio.stop();dismissWindow(id:"practice") }
}

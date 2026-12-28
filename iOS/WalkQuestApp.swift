import SwiftUI

@main
struct WalkQuestApp: App {
    @State private var store = EnvironmentStore()
    @State private var sessions = SessionStore()
    @State private var resources = ResourceStore()
    @State private var audio = CompanionAudio()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            TabView(selection:Binding(get:{sessions.destination},set:{sessions.destination=$0})) {
                NavigationStack { FoundationHome() }
                    .tabItem { Label("岛屿", systemImage: "sun.horizon") }.tag("岛屿")
                NavigationStack { AdventureMap() }
                    .tabItem { Label("运动", systemImage: "figure.walk") }.tag("运动")
                NavigationStack { FootprintsView() }
                    .tabItem { Label("足迹", systemImage: "chart.bar") }.tag("足迹")
            }
            
            .environment(store).environment(sessions).environment(resources).environment(audio)
            .task(id:phase){
                while phase == .active && !Task.isCancelled {
                    sessions.refreshDay()
                    try? await Task.sleep(for:.seconds(30))
                }
            }
            .task { await resources.load() }
            .onChange(of:phase) { _,value in
                if value != .active { sessions.saveForExit();audio.stop() }
                if value == .background { resources.cancel() }
            }
            .tint(Color(red: 0.26, green: 0.36, blue: 0.24))
        }
    }
}

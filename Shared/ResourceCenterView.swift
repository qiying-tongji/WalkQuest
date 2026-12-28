import SwiftUI

struct ResourceCenterView: View {
    @Environment(ResourceStore.self) private var resources
    @Environment(\.dismiss) private var dismiss
    @FocusState private var sourceFocused: Bool
    var body: some View {
        @Bindable var resources=resources
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    Label("资源中心",systemImage:"arrow.down.circle").font(.title.bold())
                    Text("故事和活动已内置。下载可选陪伴短句包，断网也能继续。").foregroundStyle(.secondary)
                    Text(resources.status).font(.headline).accessibilityIdentifier("resourceStatus")
                    if resources.busy {
                        ProgressView()
                        Button("取消下载") { resources.cancel() }.buttonStyle(.bordered).accessibilityIdentifier("cancelResource")
                    } else {
                        Button("下载更新") { resources.download() }.buttonStyle(.borderedProminent).accessibilityIdentifier("downloadResource")
                    }
                    ForEach(resources.packs,id:\.id) { pack in
                        VStack(alignment:.leading,spacing:10) { Text(pack.title).font(.headline);ForEach(pack.messages,id:\.self) { Text($0) } }.padding(18).frame(maxWidth:.infinity,alignment:.leading).background(.green.opacity(0.05),in:RoundedRectangle(cornerRadius:16))
                    }
                    DisclosureGroup("下载来源与检查记录") {
                        VStack(alignment:.leading,spacing:12) {
                            Text("默认使用公开HTTPS测试服务返回本项目的原创JSON资源，仅作课程演示，不是长期托管服务。可换成自己的静态HTTPS清单。").font(.footnote)
                            TextField("自定义HTTPS清单地址（留空用默认）",text:$resources.sourceURL,axis:.vertical)
                                .textFieldStyle(.roundedBorder).focused($sourceFocused).accessibilityIdentifier("resourceURL")
                                #if os(iOS)
                                .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                                #endif
                            Button("应用地址") {
                                resources.sourceURL=resources.sourceURL.trimmingCharacters(in:.whitespacesAndNewlines)
                                sourceFocused=false
                            }.accessibilityIdentifier("applySource")
                            Button("清空自定义地址") { resources.useDemoSource() }.accessibilityIdentifier("clearSource")
                            ForEach(Array(resources.logs.enumerated()),id:\.offset) { _,line in Text(line).font(.caption.monospaced()).textSelection(.enabled) }
                        }
                    }
                }.padding(24).frame(maxWidth:720).frame(maxWidth:.infinity)
            }
            #if os(iOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .navigationTitle("资源")
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成") { dismiss() } } }
        }.task { await resources.load() }
    }
}

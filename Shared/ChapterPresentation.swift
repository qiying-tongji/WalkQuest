import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct ReceiptDetail: View {
    @Environment(SessionStore.self) private var sessions
    let receipt: CompletionReceipt
    @State private var export = false
    @State private var celebrating = true
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion:Bool { systemReduceMotion || sessions.life.preferences.reduceMotion }
    private var event: StoryEvent { StoryCatalog.event(receipt.eventID) }
    private var count: Int { event.number }
    private var sceneStage:Int { receipt.isDaily ? sessions.progress(event.chapterID) : count }
    private var chapter:StoryChapter { StoryCatalog.chapter(event.chapterID) }
    var body: some View {
        VStack(alignment:.leading,spacing:22) {
            if event.chapterID==1 && !receipt.isDaily {
                LighthousePostcard(stage:count,perform:true)
            } else if event.chapterID==2 && !receipt.isDaily {
                StationPostcard(stage:count,perform:true)
            } else {
            LifeScene(chapter:event.chapterID,stage:sceneStage,choices:sessions.choices(event.chapterID)).frame(height:280)
                .overlay {
                    if count == 5 && celebrating && !reduceMotion {
                        ZStack { Color.orange.opacity(0.14);Image(systemName:"sparkles").font(.system(size:60)).foregroundStyle(.yellow) }.allowsHitTesting(false)
                    }
                }.clipShape(RoundedRectangle(cornerRadius:24))
            if count == 5 && celebrating && !reduceMotion { Button("跳过亮灯演出") { celebrating=false } }
            }
            Text(event.title).font(.system(.title,design:.serif,weight:.bold))
            if !receipt.isDaily {Text(event.opening).lineSpacing(5)}
            Text(event.ending).lineSpacing(7)
            Label(receipt.isDaily ? "已到账 \(receipt.amount)微光 · 日常已记录" : "已到账 \(receipt.amount)微光 · 1枚碎片",systemImage:"sparkles").font(.headline).accessibilityIdentifier("rewardReceipt")
            if receipt.amount == 0 { Text(receipt.moving==0 ? "放松时间单独记录。":"不足一分钟的运动当天累计，达到上限后仍会保存活动。").font(.subheadline).foregroundStyle(.secondary) }
            Text(event.change).font(.headline)
            if event.id=="C02E02" {StationTicket()}
            if event.id=="C02E05" { Label("主线完结 · 回岛后可以继续日常",systemImage:"house.fill").font(.headline).accessibilityIdentifier("bayEnding") }
            if !receipt.isDaily {Text("你的回应：\(event.choices[min(1,max(0,receipt.choice))])").font(.subheadline).foregroundStyle(.secondary)}
            Text(receipt.breakdown)
            if let steps=receipt.steps {Text("设备已记录 \(steps) 步")}
            Text(receipt.recording).font(.footnote).foregroundStyle(.secondary)
            if count == 5 {
                Label("\(chapter.place)已修复 · 免费",systemImage:chapter.symbol).font(.title3.bold()).accessibilityIdentifier("chapterComplete")
                Text("\(chapter.title)的来信与壁纸已加入足迹。\(chapter.id==2 ? "主线完。这里随时欢迎你回来。" : "下一段旅程已开放。")")
            }
            Button { export=true } label: { Label("制作本次纪念卡",systemImage:"square.and.arrow.up") }.buttonStyle(.bordered).controlSize(.large).accessibilityIdentifier("openCardExport")
        }.task {
            if count == 5 && !reduceMotion {
                try? await Task.sleep(for:.seconds(2))
                withAnimation(.easeOut(duration:0.25)) { celebrating=false }
            }
        }.sheet(isPresented:$export) { PNGExportView(receipt:receipt,wallpaper:false,stage:sceneStage,blueFlag:sessions.flagIsBlue,chapterChoices:sessions.choices(event.chapterID)) }
    }
}

struct ChapterCollectionView: View {
    var chapterID=1
    private var chapter:StoryChapter { StoryCatalog.chapter(chapterID) }
    @Environment(SessionStore.self) private var sessions
    @State private var wallpaper = false
    var body: some View {
        VStack(alignment:.leading,spacing:22) {
            Label("第\(chapterID)封来信 · \(chapter.role)",systemImage:"envelope.open").font(.title2.bold())
            if chapterID==1 { FirstLetter(text:chapter.letter) }
            else { FirstLetter(text:chapter.letter,heading:"小满的回信") }
            Divider()
            Label("\(chapter.place)壁纸",systemImage:"photo").font(.headline)
            Text("1170 × 2532 PNG · 顶部留出时间区域").font(.footnote).foregroundStyle(.secondary)
            Button("预览与导出\(chapter.place)壁纸") { wallpaper=true }.buttonStyle(.bordered).controlSize(.large).accessibilityIdentifier("openWallpaper")
        }.padding(22).background(Color.white.opacity(0.7),in:RoundedRectangle(cornerRadius:24))
            .sheet(isPresented:$wallpaper) {
                if let last=sessions.archive.receipts.first(where:{$0.eventID == chapter.events.last?.id}) {
                    PNGExportView(receipt:last,wallpaper:true,stage:5,blueFlag:sessions.flagIsBlue,chapterChoices:sessions.choices(chapterID))
                }
            }
    }
}

struct ExportArtwork: View {
    @Environment(SessionStore.self) private var sessions
    let receipt: CompletionReceipt
    let wallpaper: Bool
    let stage: Int
    let blueFlag: Bool
    var chapterChoices:[Int]=[]
    private var width: CGFloat { wallpaper ? 1170 : 1080 }
    private var height: CGFloat { wallpaper ? 2532 : 1440 }
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            if wallpaper {
                LinearGradient(colors:[Color(red:1,green:0.96,blue:0.88),Color(red:1,green:0.87,blue:0.70)],startPoint:.top,endPoint:.bottom).frame(height:420)
                LifeScene(chapter:StoryCatalog.event(receipt.eventID).chapterID,stage:stage,choices:chapterChoices.isEmpty ? [0,0,blueFlag ? 1 : 0,0,0] : chapterChoices).frame(height:1840)
                Text("微光漫游 · \(StoryCatalog.event(receipt.eventID).title)").font(.system(size:40,weight:.medium,design:.serif)).padding(60)
                Spacer(minLength:0)
            } else {
                HStack { Text("微光漫游").font(.system(size:46,weight:.semibold,design:.serif));Spacer();Text(sessions.life.preferences.islandName).font(.system(size:30)) }.padding(.horizontal,64).padding(.vertical,36)
                LifeScene(chapter:StoryCatalog.event(receipt.eventID).chapterID,stage:stage,choices:chapterChoices.isEmpty ? [0,0,blueFlag ? 1 : 0,0,0] : chapterChoices).frame(height:700).padding(.horizontal,40)
                VStack(alignment:.leading,spacing:24) {
                    Text(StoryCatalog.event(receipt.eventID).title).font(.system(size:52,weight:.semibold,design:.serif))
                    Text(receipt.confirmedAt.formatted(date:.numeric,time:.omitted)).font(.system(size:30)).foregroundStyle(.secondary)
                    Text(receipt.isDaily ? "留下 \(receipt.amount) 微光 · 一次日常" : "留下 \(receipt.amount) 微光 · 本章 \(stage)/5 枚碎片").font(.system(size:36,weight:.medium))
                    Text("运动 \(durationText(receipt.moving)) · 放松 \(durationText(receipt.segments.seconds(.rest)))\n\(receipt.recording)").font(.system(size:30)).lineSpacing(10)
                    Text("一点活动，一点新变化。").font(.system(size:34,design:.serif)).padding(.top,12)
                }.padding(64)
                Spacer(minLength:0)
            }
        }.frame(width:width,height:height,alignment:.top)
            .background(Color(red:1,green:0.97,blue:0.91)).foregroundStyle(Color(red:0.23,green:0.33,blue:0.23))
            .environment(\.colorScheme,.light).dynamicTypeSize(.large).clipped()
    }
}

struct PNGDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.png] }
    var data: Data
    init(data:Data) { self.data=data }
    init(configuration:ReadConfiguration) throws { data=configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents:data) }
}

struct PNGExportView: View {
    @Environment(SessionStore.self) private var sessions
    @Environment(\.dismiss) private var dismiss
    let receipt: CompletionReceipt
    let wallpaper: Bool
    let stage: Int
    let blueFlag: Bool
    var chapterChoices:[Int]=[]
    @State private var data: Data?
    @State private var saving = false
    @State private var busy = false
    @State private var status = "先预览，再生成文件。"
    private var width: CGFloat { wallpaper ? 1170 : 1080 }
    private var height: CGFloat { wallpaper ? 2532 : 1440 }
    private var art: some View { ExportArtwork(receipt:receipt,wallpaper:wallpaper,stage:stage,blueFlag:blueFlag,chapterChoices:chapterChoices).environment(sessions) }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    GeometryReader { g in
                        art.scaleEffect(g.size.width/width,anchor:.topLeading)
                    }.aspectRatio(width/height,contentMode:.fit).clipped()
                    Text(status).font(.footnote).accessibilityIdentifier("exportStatus")
                    if data == nil {
                        Button(busy ? "正在生成…" : "生成PNG") { generate() }.disabled(busy).buttonStyle(.borderedProminent).accessibilityIdentifier("exportPNG")
                    } else {
                        Button("保存到文件") { saving=true }.buttonStyle(.borderedProminent).accessibilityIdentifier("savePNG")
                    }
                    Text("取消导出不会撤销奖励，可随时从足迹重新生成。").font(.footnote).foregroundStyle(.secondary)
                }.padding(22).frame(maxWidth:600).frame(maxWidth:.infinity)
            }.accessibilityIdentifier("pngExportScroll").navigationTitle(wallpaper ? "\(StoryCatalog.chapter(StoryCatalog.event(receipt.eventID).chapterID).place)壁纸" : "冒险纪念卡")
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成") { dismiss() }.accessibilityIdentifier("closePNGExport") } }
        }
        .fileExporter(isPresented:$saving,document:PNGDocument(data:data ?? Data()),contentType:.png,defaultFilename:wallpaper ? "微光岛-\(receipt.eventID)-壁纸" : "微光岛-\(receipt.eventID)") { result in
            switch result { case .success:status="已保存PNG文件。";case .failure:status="未完成保存，可再次尝试；奖励不受影响。" }
        }
    }
    @MainActor private func generate() {
        busy=true
        let renderer=ImageRenderer(content:art)
        renderer.scale=1;renderer.proposedSize=ProposedViewSize(width:width,height:height)
        guard let image=renderer.cgImage, let bytes=UIImage(cgImage:image).pngData() else {
            status="生成失败，请重试。";busy=false;return
        }
        Task {
            do {
                // Keep an inspectable generated copy. File exporter saves to the user's chosen destination.
                let dir=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0].appendingPathComponent("WalkQuestExports")
                let name="\(wallpaper ? "wallpaper" : receipt.eventID)-\(UUID().uuidString).png"
                let url=dir.appendingPathComponent(name)
                try await Task.detached {
                    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
                    try bytes.write(to:url,options:.atomic)
                }.value
                data=bytes;status="PNG已生成 · \(Int(width)) × \(Int(height))";busy=false
            } catch { status="文件生成失败，请检查可用空间后重试。";busy=false }
        }
    }
}

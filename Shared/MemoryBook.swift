import SwiftUI
import UIKit
import PDFKit
import UniformTypeIdentifiers

private struct MemoryPage:Sendable {
    let title:String
    let subtitle:String
    let image:Data?
    let blocks:[String]
}
struct BookPDFDocument:FileDocument {
    static var readableContentTypes:[UTType] { [.pdf] }
    var data:Data
    init(data:Data) { self.data=data }
    init(configuration:ReadConfiguration) throws { data=configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration:WriteConfiguration) throws->FileWrapper { FileWrapper(regularFileWithContents:data) }
}
struct MemoryPDFPreview:UIViewRepresentable {
    let data:Data
    final class Coordinator { var loaded:Data? }
    func makeCoordinator()->Coordinator { Coordinator() }
    func makeUIView(context:Context)->PDFView { let v=PDFView();v.autoScales=true;v.displayMode = .singlePageContinuous;v.backgroundColor = .secondarySystemBackground;return v }
    func updateUIView(_ view:PDFView,context:Context) { if context.coordinator.loaded != data { view.document=PDFDocument(data:data);context.coordinator.loaded=data } }
}

enum MemoryBookBuilder {
    @MainActor static func generate(store:SessionStore) async throws->Data {
        let name=store.life.preferences.islandName
        let formatter=DateFormatter();formatter.locale=Locale(identifier:"zh_CN");formatter.timeZone=TimeZone(identifier:store.archive.rewardTimeZone);formatter.dateFormat="yyyy年M月d日 HH:mm"
        let timestamp=formatter.string(from:store.now)
        func scene(_ chapter:Int)->Data? {
            let art=LifeScene(chapter:chapter,stage:store.progress(chapter),choices:store.choices(chapter)).frame(width:511,height:220).environment(\.colorScheme,.light).dynamicTypeSize(.large).environment(store)
            let renderer=ImageRenderer(content:art);renderer.scale=2;renderer.proposedSize=ProposedViewSize(width:511,height:220)
            return renderer.cgImage.flatMap{UIImage(cgImage:$0).pngData()}
        }
        let latest=StoryCatalog.chapters.last{store.chapterUnlocked($0.id)}?.id ?? 1
        var pages=[MemoryPage(title:name,subtitle:"微光漫游 · 我的岛屿纪念册",image:scene(latest),blocks:[
            store.storyComplete ? "微光不散场\n灯塔和车站，十个小小的开始。" : "旅程进行中\n已留下的变化，在这里好好保存。",
            "主线 \(store.completedCount)/10 · 修复 \(store.repairCount)/2 · 朋友 \(store.residents.count)位",
            "生成时间：\(timestamp)\n仅使用已本人确认并保存的活动与选择。未完成章节不会补写来信或成果。",
            "运动与放松分别汇总，均由本人确认。散步仅在设备授权并返回数据时显示步数，不推算动作次数。"
        ])]
        for chapter in StoryCatalog.chapters {
            let count=store.progress(chapter.id);let unlocked=store.chapterUnlocked(chapter.id)
            var blocks=[String]()
            for event in chapter.events {
                if let r=store.archive.receipts.first(where:{$0.eventID==event.id && !$0.isDaily}) {
                    blocks.append("✓ \(event.title)\n回应：\(event.choices[min(1,max(0,r.choice))]) · 有效\(Int(r.activeSeconds))秒 · 到账\(r.amount)微光")
                } else { blocks.append("○ \(event.title) · \(unlocked ? "未完成" : "未解锁")") }
            }
            blocks.append(count==5 ? "来自\(chapter.role)的信\n\(chapter.letter)" : "来信尚未解锁\n\(unlocked ? "完成本章五个事件后，这封信会加入纪念册。" : "完成上一章后开启，不提前记录未经历的成果。")")
            pages.append(MemoryPage(title:"第\(chapter.id)章 · \(chapter.title)",subtitle:count==5 ? "\(chapter.place)已修复 · 5/5" : unlocked ? "进行中（未完成） · \(count)/5" : "未解锁 · 0/5",image:unlocked ? scene(chapter.id) : nil,blocks:blocks))
        }
        let receipts=store.archive.receipts
        let days=Set(receipts.filter{$0.moving>0}.map(\.rewardDay)).count
        let totalSeconds=Int(receipts.reduce(0){$0+$1.moving})
        let inventory=store.life.purchases.map { purchase in
            let place=store.life.placements.first{$0.item==purchase.item}.map{"\(StoryCatalog.chapter($0.chapter).place) · 已布置"} ?? "背包"
            return "\(purchase.item.title) \(purchase.paid)微光（\(place)）"
        }.joined(separator:"；")
        pages.append(MemoryPage(title:"留下的小小行动",subtitle:"截至\(timestamp) · 本地记录汇总",image:nil,blocks:[
            "已确认活动 \(receipts.count)次 · 有效活动日 \(days)天\n主线 \(store.completedCount)次 · 日常 \(receipts.filter(\.isDaily).count)次 · 运动 \(totalSeconds)秒 · 放松 \(Int(receipts.reduce(0){$0+$1.segments.seconds(.rest)}))秒",
            "微光流水\n累计获得 \(store.totalEarned) · 装饰消费 \(store.life.spent) · 当前可用 \(store.balance)",
            "我的小物\n\(inventory.isEmpty ? "尚未购买装饰。" : inventory)",
            store.completedIDs.contains("C02E02") ? "收藏 · 微光岛站台票，凭票可在海边无限次停留。" : "站台票 · 尚未收到",
            "这一周\n\(store.weeklyReview)",
            "休息不会扣除微光、撤销修复。小岛一直都在。"
        ]))
        return try await render(pages:pages,name:name)
    }
    private static func render(pages:[MemoryPage],name:String) async throws->Data {
        try await Task.detached(priority:.userInitiated) {
            let bounds=CGRect(x:0,y:0,width:595,height:842)
            let format=UIGraphicsPDFRendererFormat();format.documentInfo=[kCGPDFContextTitle as String:"\(name) · 微光漫游纪念册",kCGPDFContextAuthor as String:"WalkQuest"]
            let renderer=UIGraphicsPDFRenderer(bounds:bounds,format:format)
            var overflow:Int?
            let data=renderer.pdfData { context in
                for (index,page) in pages.enumerated() {
                    context.beginPage()
                    UIColor(red:1,green:0.97,blue:0.91,alpha:1).setFill();context.cgContext.fill(bounds)
                    let ink=UIColor(red:0.20,green:0.29,blue:0.21,alpha:1)
                    func text(_ text:String,y:CGFloat,size:CGFloat,bold:Bool=false,width:CGFloat=511)->CGFloat {
                        let paragraph=NSMutableParagraphStyle();paragraph.lineSpacing=4;paragraph.lineBreakMode = .byWordWrapping
                        let attributes:[NSAttributedString.Key:Any]=[.font:bold ? UIFont.boldSystemFont(ofSize:size) : UIFont.systemFont(ofSize:size),.foregroundColor:ink,.paragraphStyle:paragraph]
                        let rect=(text as NSString).boundingRect(with:CGSize(width:width,height:2000),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:attributes,context:nil)
                        (text as NSString).draw(with:CGRect(x:42,y:y,width:width,height:ceil(rect.height)+2),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:attributes,context:nil)
                        return ceil(rect.height)+2
                    }
                    var y:CGFloat=40
                    y += text(page.title,y:y,size:index==0 ? 30 : 24,bold:true)+10
                    y += text(page.subtitle,y:y,size:12)+18
                    if let data=page.image,let image=UIImage(data:data) {
                        image.draw(in:CGRect(x:42,y:y,width:511,height:220));y += 238
                    } else if index>0 && index<7 {
                        UIColor(red:0.90,green:0.90,blue:0.82,alpha:1).setFill();UIBezierPath(roundedRect:CGRect(x:42,y:y,width:511,height:95),cornerRadius:12).fill()
                        _=text("这一页，留给往后的相遇。",y:y+36,size:16,bold:true);y += 113
                    }
                    for block in page.blocks {
                        let font:CGFloat=index==3 ? 12 : index==0 ? 16 : 12
                        let height=text(block,y:y,size:font);y += height+(index==3 ? 14 : 12)
                    }
                    // A hard layout guard prevents delivering a page with clipped text.
                    if y>787 { overflow=index+1 }
                    ink.withAlphaComponent(0.35).setStroke();let line=UIBezierPath();line.move(to:CGPoint(x:42,y:797));line.addLine(to:CGPoint(x:553,y:797));line.stroke()
                    _=text("微光漫游 · \(name)",y:805,size:10)
                    let footer="\(index+1) / \(pages.count)" as NSString
                    footer.draw(at:CGPoint(x:520,y:805),withAttributes:[.font:UIFont.systemFont(ofSize:10),.foregroundColor:ink])
                }
            }
            if let overflow { throw BookLayoutError.pageOverflow(overflow) }
            return data
        }.value
    }
    private enum BookLayoutError:Error { case pageOverflow(Int) }
}

struct MemoryBookView:View {
    @Environment(SessionStore.self) private var sessions
    @Environment(\.dismiss) private var dismiss
    @State private var bytes:Data?
    @State private var busy=false
    @State private var saving=false
    @State private var status="封面＋两章各页＋记录汇总，共4页。未完成章保留真实进度。"
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    Text("带走这一段微光").font(.title2.bold())
                    Text("\(sessions.life.preferences.islandName) · 主线 \(sessions.completedCount)/10 · 修复 \(sessions.repairCount)/2").font(.subheadline)
                    if let bytes {
                        Button("保存PDF到文件") { saving=true }.foregroundStyle(.white).buttonStyle(.borderedProminent).controlSize(.large).accessibilityIdentifier("saveMemoryPDF")
                        MemoryPDFPreview(data:bytes).frame(height:500).clipShape(RoundedRectangle(cornerRadius:16)).accessibilityIdentifier("memoryPDFPreview")
                        Button("重新生成当前记录") { generate() }.disabled(busy).frame(minHeight:44)
                    } else {
                        ForEach(StoryCatalog.chapters) { c in
                            HStack { Image(systemName:sessions.chapterFinished(c.id) ? "checkmark.circle" : "lock");Text("第\(c.id)章 · \(c.title)");Spacer();Text("\(sessions.progress(c.id))/5").font(.caption) }.padding(12).background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:12))
                        }
                        Button(busy ? "正在制作…" : "生成PDF并预览") { generate() }.foregroundStyle(.white).buttonStyle(.borderedProminent).controlSize(.large).disabled(busy).accessibilityIdentifier("generateMemoryPDF")
                    }
                    if busy { ProgressView("正在整理已保存的记录") }
                    Text(status).font(.footnote).accessibilityIdentifier("memoryPDFStatus")
                    Text("导出是当前存档的快照。取消或保存失败不会撤销奖励或消费。").font(.footnote).foregroundStyle(.secondary)
                }.padding(24).frame(maxWidth:720).frame(maxWidth:.infinity)
            }.accessibilityIdentifier("memoryBookScroll").background(Color(red:1,green:0.97,blue:0.91)).navigationTitle("岛屿纪念册")
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成") { dismiss() }.accessibilityIdentifier("closeMemoryBook") } }
        }.fileExporter(isPresented:$saving,document:BookPDFDocument(data:bytes ?? Data()),contentType:.pdf,defaultFilename:"\(sessions.life.preferences.islandName)-微光纪念册") { result in
            switch result {
            case .success(let url):
                status="PDF已保存。"
                #if DEBUG
                // A debug receipt makes the system-created copy inspectable during simulator acceptance.
                let folder=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0].appendingPathComponent("WalkQuestExports")
                try? url.absoluteString.write(to:folder.appendingPathComponent("last-system-export.txt"),atomically:true,encoding:.utf8)
                #endif
            case .failure:status="未完成保存，可以重试；进度不受影响。"
            }
        }
    }
    @MainActor private func generate() {
        busy=true;status="正在制作4页纪念册…"
        Task {
            await Task.yield()
            do {
                let data=try await MemoryBookBuilder.generate(store:sessions)
                guard let pdf=PDFDocument(data:data),pdf.pageCount==4 else { throw CocoaError(.fileWriteUnknown) }
                let folder=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0].appendingPathComponent("WalkQuestExports")
                let url=folder.appendingPathComponent("memory-\(sessions.completedCount)-\(UUID().uuidString).pdf")
                try await Task.detached { try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true);try data.write(to:url,options:.atomic) }.value
                bytes=data;status="PDF已生成 · 4页 · 主线\(sessions.completedCount)/10"
            } catch { status="纪念册未生成，请重试或检查存储空间；已有进度不受影响。" }
            busy=false
        }
    }
}

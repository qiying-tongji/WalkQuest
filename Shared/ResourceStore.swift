import Foundation
import Observation

struct RelaxationPack: Codable, Sendable {
    var id: String
    var title: String
    var messages: [String]
}
struct ResourceAsset: Codable, Sendable {
    var id: String
    var url: URL
    var byteSize: Int
    var revision: String
}
struct ResourceManifest: Codable, Sendable {
    var schemaVersion: Int
    var contentVersion: String
    var assets: [ResourceAsset]
}
struct ResourceInstall: Codable, Sendable {
    var folder: String
    var manifest: ResourceManifest
}
enum ResourceIssue: Error { case invalidManifest, invalidAsset, tooLarge, badHTTP(Int) }

enum DemoResources {
    static let base=RelaxationPack(id:"local",title:"岛上的小小陪伴",messages:["一点活动，一点新变化。休息也没关系。"])
    static let packs=[RelaxationPack(id:"seaside",title:"海边慢慢走",messages:["听一听周围的风，按自己的节奏走。","不用赶路，停一会儿也很好。"]),RelaxationPack(id:"indoors",title:"给自己留一点空隙",messages:["坐稳以后，再让眼睛休息一会儿。","今天想少做一点，也没关系。"])]
    static func endpoint(_ data:Data)->URL {
        URL(string:"https://httpbingo.org/base64/"+data.base64EncodedString().addingPercentEncoding(withAllowedCharacters:.alphanumerics)!)!
    }
    static var manifestURL: URL {
        let assets=packs.map { pack -> ResourceAsset in
            let data=try! JSONEncoder().encode(pack)
            return ResourceAsset(id:pack.id,url:endpoint(data),byteSize:data.count,revision:"1")
        }
        return endpoint(try! JSONEncoder().encode(ResourceManifest(schemaVersion:1,contentVersion:"seaside-1",assets:assets)))
    }
}

actor ResourceCache {
    private let root: URL
    init(root:URL) { self.root=root }
    private func valid(_ value:String)->Bool { !value.isEmpty && value.count<80 && value.allSatisfy{$0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_")} }
    private func validate(_ m:ResourceManifest) throws {
        guard m.schemaVersion == 1,valid(m.contentVersion),!m.assets.isEmpty,m.assets.count<=20,
              Set(m.assets.map(\.id)).count == m.assets.count,
              m.assets.allSatisfy({valid($0.id) && valid($0.revision) && $0.url.scheme == "https" && $0.byteSize>0 && $0.byteSize<=50*1024*1024}) else { throw ResourceIssue.invalidManifest }
    }
    func cached() -> [RelaxationPack]? {
        do {
            let info=try JSONDecoder().decode(ResourceInstall.self,from:Data(contentsOf:root.appendingPathComponent("active.json")))
            guard valid(info.folder) else { return nil };try validate(info.manifest)
            return try info.manifest.assets.map { a in
                let bytes=try Data(contentsOf:root.appendingPathComponent(info.folder).appendingPathComponent(a.id+".json"))
                guard bytes.count==a.byteSize else { throw ResourceIssue.invalidAsset }
                return try Self.pack(bytes,expectedID:a.id)
            }
        } catch { return nil }
    }
    private static func pack(_ data:Data,expectedID:String) throws -> RelaxationPack {
        let p=try JSONDecoder().decode(RelaxationPack.self,from:data)
        guard p.id==expectedID,!p.title.isEmpty,p.title.count<=80,!p.messages.isEmpty,p.messages.count<=50,p.messages.allSatisfy({!$0.isEmpty && $0.count<=500}) else { throw ResourceIssue.invalidAsset }
        return p
    }
    static func fetch(_ url:URL,limit:Int,session:URLSession) async throws -> (Data,Int) {
        guard url.scheme == "https" else { throw ResourceIssue.invalidManifest }
        var request=URLRequest(url:url);request.timeoutInterval=30;request.cachePolicy = .reloadIgnoringLocalCacheData
        let (stream,response)=try await session.bytes(for:request)
        guard let http=response as? HTTPURLResponse,response.url?.scheme == "https" else { throw ResourceIssue.invalidManifest }
        guard (200...299).contains(http.statusCode) else { throw ResourceIssue.badHTTP(http.statusCode) }
        if response.expectedContentLength>limit { throw ResourceIssue.tooLarge }
        var data=Data()
        for try await byte in stream {
            try Task.checkCancellation()
            guard data.count<limit else { throw ResourceIssue.tooLarge }
            data.append(byte)
        }
        return (data,http.statusCode)
    }
    func install(from url:URL,session:URLSession,log:@Sendable @escaping (String) async -> Void) async throws -> [RelaxationPack] {
        await log("正在发送HTTPS清单请求 · \(url.host ?? "")")
        let (bytes,status)=try await Self.fetch(url,limit:1024*1024,session:session)
        await log("清单 HTTP \(status) · \(bytes.count)字节")
        let manifest=try JSONDecoder().decode(ResourceManifest.self,from:bytes)
        try validate(manifest)
        try Task.checkCancellation()
        let version="v-"+UUID().uuidString
        let folder=root.appendingPathComponent(version)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        do {
            var installed:[RelaxationPack]=[]
            // Only two network tasks run at once.
            for base in stride(from:0,to:manifest.assets.count,by:2) {
                let chunk=Array(manifest.assets[base..<min(base+2,manifest.assets.count)])
                let values=try await withThrowingTaskGroup(of:(ResourceAsset,Data,RelaxationPack).self) { group in
                    for asset in chunk {
                        group.addTask {
                            var last: Error=ResourceIssue.invalidAsset
                            for attempt in 0...1 {
                                do {
                                    let (data,code)=try await Self.fetch(asset.url,limit:asset.byteSize,session:session)
                                    guard data.count==asset.byteSize else { throw ResourceIssue.invalidAsset }
                                    let pack=try Self.pack(data,expectedID:asset.id)
                                    await log("\(asset.id) HTTP \(code) · \(data.count)/\(asset.byteSize)字节 · 校验通过")
                                    return (asset,data,pack)
                                } catch {
                                    if Task.isCancelled { throw CancellationError() }
                                    last=error
                                    if attempt==0 { await log("\(asset.id) 下载失败，重试1次") }
                                }
                            }
                            throw last
                        }
                    }
                    var results:[(ResourceAsset,Data,RelaxationPack)]=[]
                    for try await value in group { results.append(value) }
                    return results
                }
                for (asset,data,pack) in values {
                    try Task.checkCancellation()
                    try data.write(to:folder.appendingPathComponent(asset.id+".json"),options:.atomic)
                    installed.append(pack)
                }
            }
            try Task.checkCancellation()
            let marker=try JSONEncoder().encode(ResourceInstall(folder:version,manifest:manifest))
            try marker.write(to:root.appendingPathComponent("active.json"),options:.atomic)
            // Old versions remain valid until the new marker is committed.
            let old=(try? FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)) ?? []
            for dir in old where dir.lastPathComponent.hasPrefix("v-") && dir.lastPathComponent != version { try? FileManager.default.removeItem(at:dir) }
            return installed.sorted{$0.id<$1.id}
        } catch {
            try? FileManager.default.removeItem(at:folder)
            throw error
        }
    }
}

@MainActor @Observable final class ResourceStore {
    var sourceURL=""
    private(set) var packs:[RelaxationPack]=[]
    private(set) var busy=false
    private(set) var status="使用内置资源 · 离线可用"
    private(set) var logs:[String]=[]
    @ObservationIgnored private var task: Task<Void,Never>?
    @ObservationIgnored private let cache: ResourceCache
    @ObservationIgnored private let session: URLSession
    var greeting:String { packs.first?.messages.first ?? DemoResources.base.messages[0] }
    init(root:URL?=nil,session:URLSession = .shared) {
        #if DEBUG
        let testing=ProcessInfo.processInfo.arguments.contains("--ui-testing")
        let root=root ?? FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0].appendingPathComponent(testing ? "WalkQuestResourceTests" : "WalkQuestResources")
        if testing && ProcessInfo.processInfo.arguments.contains("--reset-test-resources") { try? FileManager.default.removeItem(at:root) }
        #else
        let root=root ?? FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0].appendingPathComponent("WalkQuestResources")
        #endif
        cache=ResourceCache(root:root);self.session=session
    }
    func load() async {
        guard !busy else { return }
        if let saved=await cache.cached() { packs=saved;status="使用已校验缓存 · 离线可用" }
    }
    func download() {
        guard !busy else { return }
        guard let url=sourceURL.isEmpty ? DemoResources.manifestURL : URL(string:sourceURL),url.scheme=="https",url.host != nil else { status="请输入有效HTTPS清单地址，继续使用当前资源";return }
        busy=true;logs=[];status="正在下载资源…"
        task=Task {
            do {
                let installed=try await cache.install(from:url,session:session) { [weak self] line in
                    await self?.append(line)
                }
                packs=installed;status="下载成功 · 已校验并安装\(installed.count)个资源包"
            } catch {
                let cancelled=Task.isCancelled || (error as? URLError)?.code == .cancelled
                if let old=await cache.cached() { packs=old }
                status=(cancelled ? "已取消" : "下载失败")+(packs.isEmpty ? " · 回退内置资源" : " · 保留已校验缓存")
                append(cancelled ? "请求已取消，未安装临时资源" : "请求失败：\(String(describing:error))；现有资源仍可用")
            }
            busy=false;task=nil
        }
    }
    private func append(_ line:String) { logs.append(line);if logs.count>30 { logs.removeFirst() } }
    func cancel() { task?.cancel() }
    func useDemoSource() { sourceURL="" }
}

import Foundation

@main struct ResourceChecks {
    static func main() async throws {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent("WalkQuest-resource-check-\(UUID())")
        defer { try? FileManager.default.removeItem(at:dir) }
        let cache=ResourceCache(root:dir)
        let initial=await cache.cached();precondition(initial == nil);print("PASS: fresh install uses bundled resources")
        let packs=try await cache.install(from:DemoResources.manifestURL,session:.shared) { line in print(line) }
        precondition(packs.count==2);print("PASS: real HTTPS manifest and two resources installed")
        let restarted=ResourceCache(root:dir);let saved=await restarted.cached();precondition(saved?.count==2);print("PASS: installed cache reloads offline")
        do {
            _=try await restarted.install(from:URL(string:"https://127.0.0.1:9/unreachable.json")!,session:.shared) { print($0) }
            preconditionFailure("unreachable server must fail")
        } catch { let old=await restarted.cached();precondition(old?.count==2);print("PASS: real connection failure preserves installed cache") }
        let task=Task { try await restarted.install(from:URL(string:"https://httpbingo.org/delay/5")!,session:.shared) { print($0) } }
        try await Task.sleep(for:.milliseconds(500));task.cancel()
        do { _=try await task.value;preconditionFailure("cancellation must fail") } catch {
            precondition(task.isCancelled);let old=await restarted.cached();precondition(old?.count==2);print("PASS: actual pending HTTPS request cancels without changing cache")
        }
        let invalid=Data("{\"schemaVersion\":99,\"contentVersion\":\"bad\",\"assets\":[]}".utf8)
        do { _=try await restarted.install(from:DemoResources.endpoint(invalid),session:.shared) { print($0) };preconditionFailure("unknown schema accepted") }
        catch { let old=await restarted.cached();precondition(old?.count==2);print("PASS: unknown manifest schema rejected without losing cache") }
        print("All resource checks passed")
    }
}

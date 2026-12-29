import Foundation

typealias Object = [String:Any]
let root = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Library/Application Support/Folio/Connect")
struct Failure: Error { let text: String; init(_ text: String) { self.text = text } }
func encode(_ input: Any) throws -> Data {
    try JSONSerialization.data(withJSONObject: input, options: [.sortedKeys, .withoutEscapingSlashes])
}
func spec(_ name: String, _ description: String, _ keys: [String], write: Bool = false) -> Object {
    let fields = Dictionary(uniqueKeysWithValues: keys.map { ($0, ["type":"string"]) })
    return ["name":name, "description":description,
            "inputSchema":["type":"object","properties":fields,"required":keys,"additionalProperties":false] as Object,
            "annotations":["readOnlyHint":!write,"destructiveHint":false,"openWorldHint":false,"idempotentHint":!write]]
}
let tools = [
    spec("folio_search", "Find up to 30 explicitly shared pages by title or text. Empty query lists recent pages.", ["query"]),
    spec("folio_read", "Read one shared page by its id. The result contains plain text.", ["id"]),
    spec("folio_agenda", "Read upcoming event titles and times if shared in Folio.", []),
    spec("folio_propose_note", "Queue a new note for review. The user must explicitly accept it in Folio.", ["title","body"], write: true)
]

func call(_ request: Object) throws -> Object {
    let args = request["arguments"] as? Object ?? [:]
    guard let data = try? Data(contentsOf: root.appendingPathComponent("Shared.json")),
          let payload = try JSONSerialization.jsonObject(with: data) as? Object,
          let date = payload["updated"] as? String else {
        throw Failure("Open Folio > Settings > Folio Connect and enable sharing.")
    }
    let pages = payload["pages"] as? [Object] ?? []
    switch request["name"] as? String {
    case "folio_search":
        guard let query = args["query"] as? String else { throw Failure("Expected query") }
        let found = pages.filter {
            query.isEmpty || (($0["title"] as? String ?? "") + " " + ($0["text"] as? String ?? "")).localizedCaseInsensitiveContains(query)
        }.prefix(30).map { $0.filter { $0.key != "text" } }
        return ["pages":found, "updated":date]
    case "folio_read":
        guard let id = args["id"] as? String, let page = pages.first(where: { $0["id"] as? String == id }) else { throw Failure("Page unavailable or not shared.") }
        return ["page":page, "updated":date]
    case "folio_agenda":
        guard let agenda = payload["agenda"] as? [Object] else { throw Failure("Agenda sharing is disabled.") }
        return ["events":agenda,"updated":date]
    case "folio_propose_note":
        guard payload["drafts"] as? Bool == true else { throw Failure("Draft proposals disabled.") }
        guard let title = args["title"] as? String, let body = args["body"] as? String,
              (1...200).contains(title.count), (1...100000).contains(body.utf8.count) else { throw Failure("Expected a title of 1–200 characters and body of 1–100000 bytes.") }
        let directory = root.appendingPathComponent("Inbox")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        guard try FileManager.default.contentsOfDirectory(atPath: directory.path).count < 50 else { throw Failure("Review pending drafts first.") }
        let id = UUID().uuidString
        try encode(["id":id, "title":title, "body":body]).write(to: directory.appendingPathComponent(id + ".json"), options: .atomic)
        return ["id":id, "status":"Awaiting approval in Folio settings"]
    default: throw Failure("Unknown tool.")
    }
}

func respond(_ obj: Object) throws -> Object? {
    guard let id = obj["id"] else { return nil }
    let params = obj["params"] as? Object ?? [:]
    var reply: Object = ["jsonrpc":"2.0","id":id]
    switch obj["method"] as? String {
    case "initialize":
        let requested = params["protocolVersion"] as? String ?? ""
        let supported = ["2024-11-05","2025-03-26","2025-06-18","2025-11-25"]
        reply["result"] = ["protocolVersion":supported.contains(requested) ? requested : "2025-11-25",
                           "capabilities":["tools":Object()], "serverInfo":["name":"folio-connect","version":"0.2.0"]] as Object
    case "ping": reply["result"] = Object()
    case "tools/list": reply["result"] = ["tools":tools]
    case "tools/call":
        do {
            let result = try call(params)
            reply["result"] = ["content":[["type":"text","text":String(decoding: try encode(result), as: UTF8.self)]]]
        } catch {
            let message = (error as? Failure)?.text ?? "Could not access the local Folio exchange folder."
            reply["result"] = ["isError":true, "content":[["type":"text","text":message]]] as Object
        }
    default: reply["error"] = ["code":-32601,"message":"Unknown method"] as Object
    }
    return reply
}

while let line = readLine() {
    do {
        guard let input = try JSONSerialization.jsonObject(with: Data(line.utf8)) as? Object,
              let reply = try respond(input) else { continue }
        FileHandle.standardOutput.write(try encode(reply) + [10])
    } catch {
        print(#"{"jsonrpc":"2.0","id":null,"error":{"code":-32700,"message":"Invalid JSON"}}"#)
        fflush(stdout)
    }
}

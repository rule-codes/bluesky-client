import Bluesky_Client
import Byte
import HTTP
import HTTP_Client
import IETF_RFC_9110
import ISO_8601
import Synchronization
import Testing

@Suite
struct `Bluesky.Client Tests` {
    struct Seen: Equatable {
        var method: String
        var address: String
        var bearer: String?
        var type: String?
        var body: String
    }

    final class Wire: Sendable {
        let seen = Mutex<[Seen]>([])
        let answers: Mutex<[(part: String, status: Int, body: String)]>

        init(_ answers: [(part: String, status: Int, body: String)]) {
            self.answers = Mutex(answers)
        }

        /// A client that records each request and answers it with the first answer left whose part its address holds.
        var client: HTTP.Client {
            HTTP.Client { [self] request throws(HTTP.Client.Error) in
                let address = request.target.reference ?? ""
                let header = { (name: String) in request.headers.first { $0.name.description.lowercased() == name }?.value.description }
                let body = String(decoding: (request.content ?? []).map(\.bitPattern), as: UTF8.self)
                seen.withLock {
                    $0.append(
                        Seen(method: "\(request.method)", address: address, bearer: header("authorization"), type: header("content-type"), body: body)
                    )
                }
                let answer = answers.withLock { answers -> (part: String, status: Int, body: String)? in
                    guard let index = answers.firstIndex(where: { address.contains($0.part) }) else { return nil }
                    return answers.remove(at: index)
                }
                guard let answer else { throw .unreachable }
                return IETF.RFC.`9110`.Message.Response(status: .init(answer.status), headers: [], content: answer.body.utf8.map { Byte($0) })
            }
        }
    }

    static let blob = #"{"$type":"blob","ref":{"$link":"bafkreiinvented"},"mimeType":"video/mp4","size":3}"#

    static func session() throws -> Bluesky.Atproto.Server.Session {
        .init(did: try #require(Bluesky.Atproto.DID("did:plc:invented")), handle: "lantern.example", access: "access", refresh: "refresh", confirmed: true, server: "https://pds.example/")
    }

    @Test
    func `a session is opened at the entry with the identifier and the password, and reads the account's own server`() async throws {
        let reply =
            #"{"accessJwt":"access","refreshJwt":"refresh","handle":"lantern.example","did":"did:plc:invented","emailConfirmed":true,"#
            + ##""didDoc":{"service":[{"id":"#atproto_pds","serviceEndpoint":"https://pds.example"}]}}"##
        let wire = Wire([("createSession", 200, reply)])
        let session = try await Bluesky.Client(client: wire.client).session(identifier: "lantern.example", password: "abcd-efgh")
        #expect(session.server == "https://pds.example" && session.access == "access" && session.confirmed == true)
        let seen = try #require(wire.seen.withLock { $0.first })
        #expect(seen.method.uppercased().contains("POST"))
        #expect(seen.address == "https://bsky.social/xrpc/com.atproto.server.createSession")
        #expect(seen.type == "application/json" && seen.bearer == nil)
        #expect(seen.body == #"{"identifier":"lantern.example","password":"abcd-efgh"}"#)
    }

    @Test
    func `a refused session carries the status and the server's own words`() async throws {
        let wire = Wire([("createSession", 401, #"{"error":"AuthenticationRequired","message":"Invalid identifier or password"}"#)])
        await #expect(throws: Bluesky.Client.Error.refused(status: 401, failure: .init(error: "AuthenticationRequired", message: "Invalid identifier or password"))) {
            try await Bluesky.Client(client: wire.client).session(identifier: "lantern.example", password: "wrong")
        }
        await #expect(throws: Bluesky.Client.Error.unreachable(.unreachable)) {
            try await Bluesky.Client(client: Wire([]).client).session(identifier: "lantern.example", password: "x")
        }
    }

    @Test
    func `a video goes to the video service with a token bound to the account's server, and its blob comes after the job is done`() async throws {
        let wire = Wire([
            ("getServiceAuth", 200, #"{"token":"service"}"#),
            ("uploadVideo", 200, #"{"jobStatus":{"jobId":"j1","did":"did:plc:invented","state":"JOB_STATE_CREATED"}}"#),
            ("getJobStatus", 200, #"{"jobStatus":{"jobId":"j1","did":"did:plc:invented","state":"JOB_STATE_ENCODING"}}"#),
            ("getJobStatus", 200, #"{"jobStatus":{"jobId":"j1","did":"did:plc:invented","state":"JOB_STATE_COMPLETED","blob":\#(Self.blob)}}"#),
        ])
        let client = Bluesky.Client(client: wire.client)
        let job = try await client.upload([1, 2, 3].map { Byte($0) }, name: "a film.mp4", session: Self.session(), expiry: 1_795_001_800)
        let pauses = Mutex(0)
        let blob = try await client.blob(of: job, rounds: 5) { pauses.withLock { $0 += 1 } }
        #expect(blob == .init(link: "bafkreiinvented", type: "video/mp4", size: 3))
        #expect(pauses.withLock { $0 } == 2)
        let seen = wire.seen.withLock { $0 }
        let addresses = [
            "https://pds.example/xrpc/com.atproto.server.getServiceAuth?aud=did:web:pds.example&exp=1795001800&lxm=com.atproto.repo.uploadBlob",
            "https://video.bsky.app/xrpc/app.bsky.video.uploadVideo?did=did:plc:invented&name=a%20film.mp4",
            "https://video.bsky.app/xrpc/app.bsky.video.getJobStatus?jobId=j1",
            "https://video.bsky.app/xrpc/app.bsky.video.getJobStatus?jobId=j1",
        ]
        #expect(seen.map(\.address) == addresses)
        #expect(seen[0].bearer == "Bearer access")
        #expect(seen[1].bearer == "Bearer service" && seen[1].type == "video/mp4" && seen[1].body.utf8.elementsEqual([1, 2, 3]))
    }

    @Test
    func `a video the service already has is a finished job, a failed job is a failure, and a slow one is pending`() async throws {
        let known = #"{"jobId":"j1","did":"did:plc:invented","state":"JOB_STATE_COMPLETED","error":"already_exists","blob":\#(Self.blob)}"#
        let wire = Wire([
            ("getServiceAuth", 200, #"{"token":"service"}"#),
            ("uploadVideo", 409, known),
            ("getJobStatus", 200, #"{"jobStatus":{"jobId":"j2","did":"did:plc:invented","state":"JOB_STATE_FAILED","error":"encoding_failure"}}"#),
            ("getJobStatus", 200, #"{"jobStatus":{"jobId":"j3","did":"did:plc:invented","state":"JOB_STATE_ENCODING"}}"#),
        ])
        let client = Bluesky.Client(client: wire.client)
        let job = try await client.upload([1, 2, 3].map { Byte($0) }, name: "film.mp4", session: Self.session(), expiry: 1)
        #expect(try await client.blob(of: job, rounds: 0) {}.link == "bafkreiinvented")
        await #expect(throws: Bluesky.Client.Error.failed(.init(id: "j2", state: .failed, error: "encoding_failure"))) {
            try await client.blob(of: .init(id: "j2", state: .init(rawValue: "JOB_STATE_CREATED")), rounds: 3) {}
        }
        await #expect(throws: Bluesky.Client.Error.pending(.init(id: "j3", state: .init(rawValue: "JOB_STATE_ENCODING")))) {
            try await client.blob(of: .init(id: "j3", state: .init(rawValue: "JOB_STATE_CREATED")), rounds: 1) {}
        }
    }

    @Test
    func `the limits are asked of the video service with a token for it`() async throws {
        let wire = Wire([("getServiceAuth", 200, #"{"token":"service"}"#), ("getUploadLimits", 200, #"{"canUpload":true,"remainingDailyVideos":25}"#)])
        let limits = try await Bluesky.Client(client: wire.client).limits(session: Self.session(), expiry: 60)
        #expect(limits == .init(allowed: true, videos: 25))
        let seen = wire.seen.withLock { $0 }
        let addresses = [
            "https://pds.example/xrpc/com.atproto.server.getServiceAuth?aud=did:web:video.bsky.app&exp=60&lxm=app.bsky.video.getUploadLimits",
            "https://video.bsky.app/xrpc/app.bsky.video.getUploadLimits",
        ]
        #expect(seen.map(\.address) == addresses)
        #expect(seen[1].bearer == "Bearer service")
    }

    @Test
    func `a post is created at the caller's key on the account's server, and a key that is taken is refused`() async throws {
        let key = Bluesky.Atproto.TID(microseconds: 1_795_000_000_000_000, clock: 7)
        let created = try ISO.`8601`.DateTime(year: 2026, month: 12, day: 7)
        let post = try #require(Bluesky.App.Feed.Post(text: "A lantern.", created: created))
        let wire = Wire([
            ("createRecord", 200, #"{"uri":"at://did:plc:invented/app.bsky.feed.post/\#(key)","cid":"bafyinvented"}"#),
            ("createRecord", 400, #"{"error":"InvalidRequest","message":"Record already exists"}"#),
        ])
        let client = Bluesky.Client(client: wire.client)
        let record = try await client.post(post, at: key, session: Self.session())
        #expect(record == .init(did: try #require(Bluesky.Atproto.DID("did:plc:invented")), collection: "app.bsky.feed.post", key: key, cid: "bafyinvented"))
        let seen = try #require(wire.seen.withLock { $0.first })
        #expect(seen.address == "https://pds.example/xrpc/com.atproto.repo.createRecord" && seen.bearer == "Bearer access")
        #expect(seen.body == #"{"repo":"did:plc:invented","collection":"app.bsky.feed.post","rkey":"\#(key)","record":{"$type":"app.bsky.feed.post","text":"A lantern.","createdAt":"\#(created)"}}"#)
        await #expect(throws: Bluesky.Client.Error.refused(status: 400, failure: .init(error: "InvalidRequest", message: "Record already exists"))) {
            try await client.post(post, at: key, session: Self.session())
        }
    }

    @Test
    func `a post is found by its key without a session, and a key with no post finds nothing`() async throws {
        let key = Bluesky.Atproto.TID(microseconds: 1_795_000_000_000_000, clock: 7)
        let did = try #require(Bluesky.Atproto.DID("did:plc:invented"))
        let wire = Wire([
            ("getRecord", 200, #"{"uri":"at://did:plc:invented/app.bsky.feed.post/\#(key)","cid":"bafyinvented","value":{"text":"A lantern."}}"#),
            ("getRecord", 400, #"{"error":"RecordNotFound","message":"Could not locate record"}"#),
            ("getRecord", 500, "down"),
        ])
        let client = Bluesky.Client(client: wire.client)
        #expect(try await client.find(key, of: did, server: "https://pds.example")?.cid == "bafyinvented")
        #expect(try await client.find(key, of: did) == nil)
        await #expect(throws: Bluesky.Client.Error.refused(status: 500, failure: nil)) { try await client.find(key, of: did) }
        let seen = wire.seen.withLock { $0 }
        #expect(seen[0].address == "https://pds.example/xrpc/com.atproto.repo.getRecord?repo=did:plc:invented&collection=app.bsky.feed.post&rkey=\(key)")
        #expect(seen[0].bearer == nil && seen[1].address.hasPrefix("https://bsky.social/xrpc/"))
        #expect(Bluesky.Client.address(of: key, by: did) == "https://bsky.app/profile/did:plc:invented/post/\(key)")
    }

    @Test
    func `every address in a text gets a link facet over its own bytes, without the marks that close a sentence`() {
        func links(_ text: String) -> [String] {
            Bluesky.Client.links(in: text).map { facet in
                let bytes = Array(text.utf8)[facet.start..<facet.end]
                #expect(facet.features == [.link(String(decoding: bytes, as: UTF8.self))])
                return String(decoding: bytes, as: UTF8.self)
            }
        }
        #expect(links("Lees het hier: https://lantern.example/a?b=1.") == ["https://lantern.example/a?b=1"])
        #expect(links("Café ☕ https://lantern.example/é, en http://two.example!") == ["https://lantern.example/é", "http://two.example"])
        #expect(Bluesky.Client.links(in: "Café ☕ https://a.example").first?.start == 10)
        #expect(links("(zie https://lantern.example/wiki_(law)) en (https://lantern.example)") == ["https://lantern.example/wiki_(law)", "https://lantern.example"])
        #expect(links("geen link: https:// of xhttps://a.example of lantern.example") == [])
        #expect(links("https://a.example\nhttps://b.example") == ["https://a.example", "https://b.example"])
    }

    @Test
    func `a video goes up in parts with one token, and its job comes from the finish`() async throws {
        let wire = Wire([
            ("getServiceAuth", 200, #"{"token":"service"}"#),
            ("startUpload", 200, #"{"jobId":"u1","partSizeBytes":2,"partCount":2,"expiresAt":"2026-12-07T18:00:00Z"}"#),
            ("partNumber=1", 200, #"{"partNumber":1,"sizeBytes":2}"#),
            ("partNumber=2", 400, #"{"error":"PartSizeMismatch","message":"expected 1"}"#),
            ("partNumber=2", 200, #"{"partNumber":2,"sizeBytes":1}"#),
            ("finishUpload", 200, #"{"completedJobId":"j9","jobStatus":{"jobId":"j9","did":"did:plc:invented","state":"JOB_STATE_CREATED"}}"#),
            ("abortUpload", 200, #"{"state":"completed","completedJobId":"j9"}"#),
        ])
        let client = Bluesky.Client(client: wire.client)
        let upload = try await client.start(size: 3, name: "a film.mp4", width: 4, height: 5, session: Self.session(), expiry: 1_795_001_800)
        #expect(upload.parts == .init(id: "u1", size: 2, count: 2) && upload.size == 3)
        try await client.send([1, 2].map { Byte($0) }, part: 1, of: upload)
        await #expect(throws: Bluesky.Client.Error.refused(status: 400, failure: .init(error: "PartSizeMismatch", message: "expected 1"))) {
            try await client.send([3, 4].map { Byte($0) }, part: 2, of: upload)
        }
        try await client.send([3].map { Byte($0) }, part: 2, of: upload)
        #expect(try await client.finish(upload).id == "j9")
        try await client.abort(upload)
        let seen = wire.seen.withLock { $0 }
        #expect(seen.map(\.address) == [
            "https://pds.example/xrpc/com.atproto.server.getServiceAuth?aud=did:web:pds.example&exp=1795001800&lxm=com.atproto.repo.uploadBlob",
            "https://video.bsky.app/xrpc/app.bsky.video.startUpload",
            "https://video.bsky.app/xrpc/app.bsky.video.uploadPart?jobId=u1&partNumber=1",
            "https://video.bsky.app/xrpc/app.bsky.video.uploadPart?jobId=u1&partNumber=2",
            "https://video.bsky.app/xrpc/app.bsky.video.uploadPart?jobId=u1&partNumber=2",
            "https://video.bsky.app/xrpc/app.bsky.video.finishUpload",
            "https://video.bsky.app/xrpc/app.bsky.video.abortUpload",
        ])
        #expect(seen.dropFirst().allSatisfy { $0.bearer == "Bearer service" })
        #expect(seen[1].type == "application/json" && seen[1].body.contains(#""sizeBytes":3"#) && seen[1].body.contains(#""height":5"#))
        #expect(seen[2].type == "application/octet-stream" && seen[2].body.utf8.elementsEqual([1, 2]) && seen[5].body == #"{"jobId":"u1"}"#)
    }
}

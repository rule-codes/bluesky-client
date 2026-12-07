public import Bluesky_App
public import Bluesky_Atproto
public import Byte
import IETF_RFC_9110

extension Bluesky.Client {
    /// Opens an upload in parts of an mp4 file of exactly `size` bytes, named `name`, for the session's
    /// account. The caller then sends every part with ``send(_:part:of:)`` and ends with ``finish(_:)``, so a
    /// file never has to be in memory whole. `expiry` is when the service's permission to store the video
    /// ends, in seconds since 1970; it has to outlast the whole upload.
    public func start(
        size: Int,
        name: String,
        width: Int? = nil,
        height: Int? = nil,
        session: Bluesky.Atproto.Server.Session,
        expiry: Int
    ) async throws(Error) -> Upload {
        var host = server(of: session)
        for scheme in ["https://", "http://"] where host.hasPrefix(scheme) {
            host.removeFirst(scheme.count)
        }
        guard let audience = Bluesky.Atproto.DID("did:web:" + host) else {
            throw .unreadable(.init("aud"))
        }
        let token = try await token(for: audience, method: Bluesky.App.Video.Upload.bound, expiry: expiry, session: session)
        let start = Bluesky.App.Video.Parts.Start(size: size, name: name, width: width, height: height)
        let bytes = try await body(.post, Self.video + Bluesky.App.Video.Parts.Start.method, bearer: token.token, type: "application/json", content: start.bytes)
        let parts = try reading { () throws(Bluesky.Atproto.Unreadable) in try Bluesky.App.Video.Parts(bytes) }
        return Upload(parts: parts, size: size, token: token.token)
    }

    /// Sends the bytes of part `number` of `upload`, counted from 1: the bytes of the file from
    /// `upload.parts.offset(of:)`, `upload.parts.length(of:in:)` of them. A part may be sent again.
    public func send(_ bytes: [Byte], part number: Int, of upload: Upload) async throws(Error) {
        let part = Bluesky.App.Video.Parts.Part(id: upload.parts.id, number: number)
        let answer = try await answer(
            .post,
            Self.video + Bluesky.App.Video.Parts.Part.method + "?" + part.query,
            bearer: upload.token,
            type: Bluesky.App.Video.Parts.Part.type,
            content: bytes
        )
        guard (200..<300).contains(answer.status) else {
            throw .refused(status: answer.status, failure: try? Bluesky.Atproto.Failure(answer.bytes))
        }
    }

    /// Puts the parts of `upload` together and gives the job that prepares the video; ``blob(of:rounds:pause:)``
    /// waits for it. It may be called again.
    public func finish(_ upload: Upload) async throws(Error) -> Bluesky.App.Video.Job {
        let end = Bluesky.App.Video.Parts.End(id: upload.parts.id)
        let bytes = try await body(.post, Self.video + Bluesky.App.Video.Parts.End.finish, bearer: upload.token, type: "application/json", content: end.bytes)
        return try reading { () throws(Bluesky.Atproto.Unreadable) in try Bluesky.App.Video.Job(bytes) }
    }

    /// Gives `upload` up, which frees what it holds of the account's allowance for the day.
    public func abort(_ upload: Upload) async throws(Error) {
        let end = Bluesky.App.Video.Parts.End(id: upload.parts.id)
        _ = try await body(.post, Self.video + Bluesky.App.Video.Parts.End.abort, bearer: upload.token, type: "application/json", content: end.bytes)
    }
}

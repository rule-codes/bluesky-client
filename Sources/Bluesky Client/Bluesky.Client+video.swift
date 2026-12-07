public import Bluesky_App
public import Bluesky_Atproto
public import Byte
import IETF_RFC_9110

extension Bluesky.Client {
    /// The video service, as scheme and host with the prefix of a method.
    static let video = "https://" + Bluesky.App.Video.host + Bluesky.Atproto.prefix

    /// What the session's account may still upload today. `expiry` is when the token for the question ends,
    /// in seconds since 1970.
    public func limits(session: Bluesky.Atproto.Server.Session, expiry: Int) async throws(Error) -> Bluesky.App.Video.Limits {
        guard let audience = Bluesky.Atproto.DID("did:web:" + Bluesky.App.Video.host) else {
            throw .unreadable(.init("aud"))
        }
        let token = try await token(for: audience, method: Bluesky.App.Video.Limits.method, expiry: expiry, session: session)
        let bytes = try await body(.get, Self.video + Bluesky.App.Video.Limits.method, bearer: token.token)
        return try reading { () throws(Bluesky.Atproto.Unreadable) in try Bluesky.App.Video.Limits(bytes) }
    }

    /// Hands the mp4 file `bytes`, named `name`, to the video service for the session's account, and gives
    /// the job. The bytes go out as they are given, without a copy of this client's own. A video the service
    /// already has comes back as a finished job with its blob. `expiry` is when
    /// the service's permission to store the video ends, in seconds since 1970; Bluesky's own app gives it 30
    /// minutes.
    public func upload(
        _ bytes: [Byte],
        name: String,
        session: Bluesky.Atproto.Server.Session,
        expiry: Int
    ) async throws(Error) -> Bluesky.App.Video.Job {
        var host = server(of: session)
        for scheme in ["https://", "http://"] where host.hasPrefix(scheme) {
            host.removeFirst(scheme.count)
        }
        guard let audience = Bluesky.Atproto.DID("did:web:" + host) else {
            throw .unreadable(.init("aud"))
        }
        let token = try await token(for: audience, method: Bluesky.App.Video.Upload.bound, expiry: expiry, session: session)
        let upload = Bluesky.App.Video.Upload(did: session.did, name: name)
        let answer = try await answer(
            .post,
            Self.video + Bluesky.App.Video.Upload.method + "?" + upload.query,
            bearer: token.token,
            type: Bluesky.App.Embed.Video.type,
            content: bytes
        )
        if (200..<300).contains(answer.status) {
            return try reading { () throws(Bluesky.Atproto.Unreadable) in try Bluesky.App.Video.Job(answer.bytes) }
        }
        if let known = try? Bluesky.App.Video.Job(answer.bytes), known.blob != nil {
            return known
        }
        throw .refused(status: answer.status, failure: try? Bluesky.Atproto.Failure(answer.bytes))
    }

    /// Where the video service stands with the job `id`.
    public func job(_ id: String) async throws(Error) -> Bluesky.App.Video.Job {
        let bytes = try await body(.get, Self.video + Bluesky.App.Video.Job.Lookup.method + "?" + Bluesky.App.Video.Job.Lookup(id: id).query)
        return try reading { () throws(Bluesky.Atproto.Unreadable) in try Bluesky.App.Video.Job(bytes) }
    }

    /// The blob of the prepared video of `job`: it asks the service up to `rounds` times, with `pause`
    /// between two questions, until the job has its blob. A failed job is ``Error/failed(_:)``, and one still
    /// in process after the last round ``Error/pending(_:)``. The data server drops a blob that no record
    /// names within minutes, so a caller posts soon after.
    public func blob(
        of job: Bluesky.App.Video.Job,
        rounds: Int,
        pause: @Sendable () async -> Void
    ) async throws(Error) -> Bluesky.Atproto.Repo.Blob {
        var job = job
        var round = 0
        while true {
            if let blob = job.blob { return blob }
            if job.state == .failed { throw .failed(job) }
            guard round < rounds else { throw .pending(job) }
            round += 1
            await pause()
            job = try await self.job(job.id)
        }
    }
}

public import Bluesky_App
public import Bluesky_Atproto
import IETF_RFC_9110

extension Bluesky.Client {
    /// Makes `post` a record of the session's account at `key`, and gives the record. The server refuses a
    /// key that already names a record, so one key makes at most one post: a caller that keeps its key and
    /// does not know whether an earlier call arrived asks ``find(_:of:)`` first.
    public func post(
        _ post: Bluesky.App.Feed.Post,
        at key: Bluesky.Atproto.TID,
        session: Bluesky.Atproto.Server.Session
    ) async throws(Error) -> Bluesky.Atproto.Repo.Record {
        let creation = Bluesky.Atproto.Repo.Record.Creation(
            repo: session.did,
            collection: Bluesky.App.Feed.Post.collection,
            key: key,
            record: post.json
        )
        let bytes = try await body(
            .post,
            server(of: session) + Bluesky.Atproto.prefix + Bluesky.Atproto.Repo.Record.Creation.method,
            bearer: session.access,
            type: "application/json",
            content: creation.bytes
        )
        return try reading { () throws(Bluesky.Atproto.Unreadable) in try Bluesky.Atproto.Repo.Record(bytes) }
    }

    /// The post at `key` of the account `did`, or nil when the account has no post there. It needs no
    /// session; `server` is the account's data server as scheme and host, and the entry when nil.
    public func find(
        _ key: Bluesky.Atproto.TID,
        of did: Bluesky.Atproto.DID,
        server: String? = nil
    ) async throws(Error) -> Bluesky.Atproto.Repo.Record? {
        let lookup = Bluesky.Atproto.Repo.Record.Lookup(repo: did, collection: Bluesky.App.Feed.Post.collection, key: key)
        let answer = try await answer(
            .get,
            (server ?? entry) + Bluesky.Atproto.prefix + Bluesky.Atproto.Repo.Record.Lookup.method + "?" + lookup.query
        )
        guard (200..<300).contains(answer.status) else {
            let failure = try? Bluesky.Atproto.Failure(answer.bytes)
            if failure?.error == Bluesky.Atproto.Repo.Record.Lookup.missing { return nil }
            throw .refused(status: answer.status, failure: failure)
        }
        return try reading { () throws(Bluesky.Atproto.Unreadable) in try Bluesky.Atproto.Repo.Record(answer.bytes) }
    }

    /// The address at which people read the post at `key` of the account `did`.
    public static func address(of key: Bluesky.Atproto.TID, by did: Bluesky.Atproto.DID) -> String {
        "https://bsky.app/profile/\(did)/post/\(key)"
    }
}

public import Bluesky_App
public import Bluesky_Atproto
import IETF_RFC_9110

extension Bluesky.Client {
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

    public static func address(of key: Bluesky.Atproto.TID, by did: Bluesky.Atproto.DID) -> String {
        let profile = "https://bsky.app/profile/"
        let post = "/post/"
        var address = ""
        address.reserveCapacity(profile.utf8.count + did.description.utf8.count + post.utf8.count + key.description.utf8.count)
        address += profile
        address += did.description
        address += post
        address += key.description
        return address
    }
}

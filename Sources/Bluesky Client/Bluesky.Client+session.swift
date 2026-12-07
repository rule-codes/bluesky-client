public import Bluesky_Atproto
import IETF_RFC_9110

extension Bluesky.Client {
    /// A new session for the account `identifier` (a handle or a DID) with `password`, an app password
    /// included. Bluesky allows an account 30 of these in 5 minutes and 300 in a day, so a caller opens one
    /// for a piece of work, never one for each look.
    public func session(identifier: String, password: String) async throws(Error) -> Bluesky.Atproto.Server.Session {
        let creation = Bluesky.Atproto.Server.Session.Creation(identifier: identifier, password: password)
        let bytes = try await body(
            .post,
            entry + Bluesky.Atproto.prefix + Bluesky.Atproto.Server.Session.Creation.method,
            type: "application/json",
            content: creation.bytes
        )
        return try reading { () throws(Bluesky.Atproto.Unreadable) in try Bluesky.Atproto.Server.Session(bytes) }
    }

    /// A token with which another service acts for the session's account: for `audience`, bound to `method`,
    /// ending at `expiry` in seconds since 1970.
    public func token(
        for audience: Bluesky.Atproto.DID,
        method: String,
        expiry: Int,
        session: Bluesky.Atproto.Server.Session
    ) async throws(Error) -> Bluesky.Atproto.Server.Token {
        let request = Bluesky.Atproto.Server.Token.Request(audience: audience, method: method, expiry: expiry)
        let bytes = try await body(
            .get,
            server(of: session) + Bluesky.Atproto.prefix + Bluesky.Atproto.Server.Token.Request.method + "?" + request.query,
            bearer: session.access
        )
        return try reading { () throws(Bluesky.Atproto.Unreadable) in try Bluesky.Atproto.Server.Token(bytes) }
    }
}

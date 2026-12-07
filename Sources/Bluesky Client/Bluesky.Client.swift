public import Bluesky
public import HTTP
public import HTTP_Client

extension Bluesky {
    /// Bluesky over an HTTP client: it opens a session, hands a video to the video service, makes a post at a
    /// key the caller keeps, and finds that post again. It keeps nothing between calls: the session, the key
    /// and every moment are the caller's.
    public struct Client: Sendable {
        /// The client the requests go out on.
        public let client: HTTP.Client

        /// Where a session is opened, as scheme and host. An account's own data server is read from its
        /// session and used after that.
        public let entry: String

        public init(client: HTTP.Client, entry: String = Bluesky.Client.entry) {
            self.client = client
            self.entry = entry
        }
    }
}

extension Bluesky.Client {
    /// Bluesky's own entry, which sends an account on to its data server.
    public static let entry = "https://bsky.social"

    /// The data server of `session`, as scheme and host: its own when the session names one, else the entry.
    func server(of session: Bluesky.Atproto.Server.Session) -> String {
        var server = session.server ?? entry
        while server.hasSuffix("/") { server.removeLast() }
        return server
    }
}

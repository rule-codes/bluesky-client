public import Bluesky_App

extension Bluesky.Client {
    /// An upload in parts that is open at the video service: the service's plan, the size of the whole file,
    /// and the token every further call of the upload goes out with.
    public struct Upload: Sendable, Hashable {
        public let parts: Bluesky.App.Video.Parts
        public let size: Int
        let token: String

        public init(parts: Bluesky.App.Video.Parts, size: Int, token: String) {
            self.parts = parts
            self.size = size
            self.token = token
        }
    }
}

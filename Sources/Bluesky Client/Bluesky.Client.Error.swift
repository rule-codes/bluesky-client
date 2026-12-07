public import Bluesky_App
public import Bluesky_Atproto
public import HTTP
public import HTTP_Client

extension Bluesky.Client {
    /// Why a call did not give its answer.
    public enum Error: Swift.Error, Sendable, Equatable {
        /// The request did not get an answer.
        case unreachable(HTTP.Client.Error)

        /// The server answered outside 2xx, with its own words when it gave them.
        case refused(status: Int, failure: Bluesky.Atproto.Failure?)

        /// The answer was not what the lexicon says: the member that is missing or of another kind.
        case unreadable(Bluesky.Atproto.Unreadable)

        /// The video service could not prepare the video.
        case failed(Bluesky.App.Video.Job)

        /// The video service was still preparing the video after the last round.
        case pending(Bluesky.App.Video.Job)
    }
}

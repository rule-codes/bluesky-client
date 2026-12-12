#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Bluesky_Client
    import HTTP
    import HTTP_Client
    import Testing

    extension Allocations {
        @Test
        func `Bluesky.Client is made from an HTTP client`() {
            let client = HTTP.Client { _ throws(HTTP.Client.Error) in throw .unreachable }
            Self.record("Bluesky.Client.init(client:entry:)", expected: 0) { Benchmark.consume(Bluesky.Client(client: client)) }
        }

        @Test
        func `Bluesky.Client gives the address of a post`() {
            let key = Bluesky.Atproto.TID(microseconds: 1_795_000_000_000_000, clock: 7)
            guard let did = Bluesky.Atproto.DID("did:plc:invented") else { return }
            Self.record("Bluesky.Client.address(of:by:)", expected: 1) { Benchmark.consume(Bluesky.Client.address(of: key, by: did)) }
        }

        @Test
        func `Bluesky.Client.Upload holds the parts of a video`() {
            let parts = Bluesky.App.Video.Parts(id: "u1", size: 2, count: 2)
            let token = "token"
            Self.record("Bluesky.Client.Upload.init(parts:size:token:)", expected: 0) {
                Benchmark.consume(Bluesky.Client.Upload(parts: parts, size: 3, token: token))
            }
        }
    }
#endif

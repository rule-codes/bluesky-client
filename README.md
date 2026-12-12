# bluesky-client

Bluesky over an HTTP client is now in [bluesky](https://github.com/rule-codes/bluesky), the package for the vendor Bluesky. A vendor's API is one package named for the vendor. Use bluesky: `Bluesky.API` is the root of its interfaces, and the product `Bluesky HTTP Client` with the trait `HTTPClient` sets the origin and the authorization: `Bluesky.API(over: try Bluesky.client(session: session, over: transport))` takes the place of `Bluesky.Client`.

## Laws

- The product `Bluesky Client` adds nothing. It exports the products `Bluesky` and `Bluesky HTTP Client` of bluesky, with the trait `HTTPClient`.

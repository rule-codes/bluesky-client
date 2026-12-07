# bluesky-client

Use this package when a program posts to Bluesky by itself: it opens a session with an app password, hands a video to Bluesky's video service, makes a post with clickable links at a record key the caller keeps, and finds that post again by its key. It goes out on an `HTTP.Client` you give it and keeps nothing between calls.

## Laws

- `session(identifier:password:)` asks Bluesky's entry; every later call of that session goes to the account's own data server, which the session names.
- `upload` asks the account's data server for a token bound to storing a blob, and sends the mp4 file whole to the video service with it. `blob(of:rounds:pause:)` asks the service for the job until it has its blob; a failed job and a job still in process after the last round are errors of their own. The pause between two questions is the caller's.
- `post(_:at:session:)` creates the record at the caller's key. The server refuses a key that already names a record, so one key makes at most one post, however often the call is repeated.
- `find(_:of:server:)` needs no session. It gives nil only when the server says the record is not there; any other failure is thrown.
- `links(in:)` gives a link facet for every `http://` and `https://` address in a text, over that address's UTF-8 bytes, without the punctuation that closes a sentence.
- An answer outside 2xx is `Error.refused` with the status and the server's own error and message when it gave them.

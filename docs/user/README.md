# Store and resume a review

Build with `stack build`. Choose a new database path in an existing local directory. Run each command as a separate process.

```sh
stack run sqlite-review -- start "$PWD/review.db"
stack run sqlite-review -- approve "$PWD/review.db"
stack run sqlite-review -- approve "$PWD/review.db"
```

The first invocation installs a versioned workflow and waits for a decision. The next invocation reopens the original files, admits the review and commits revision 1. Repeating approval reports the same completed revision. The [example](../../examples/review/Main.hs) imports the public adapter. Its operation IDs belong to one fixed example review.

Keep the main file and its adjacent `.continuity` file together. Driver operations bracket their own connections. A handle holds a cache, so exiting requires no application-managed connection close. Use `reopen` for an ordinary process restart and the documented resume-point procedure for a restored backup.

The host retains stable IDs and exact intent bytes before submission. A lost acknowledgement can require an outcome lookup or inquiry at the receiver. The application owns authorization, approved records and their retention. See the [storage contract](../developer/architecture/sqlite.md).

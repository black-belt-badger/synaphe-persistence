# Current state

Synaphe Persistence implements schema 3 SQLite storage for the v0.8.18 engine. The public adapter lives in this package. The [contract](../docs/developer/architecture/sqlite.md) covers open, reopen, migration, file continuity and failure handling. The shared driver conformance tests run against memory and SQLite. A separate process test covers worker termination and competing resumes.

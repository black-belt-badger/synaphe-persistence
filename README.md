# Synaphe Persistence

The Haskell package `synaphe-persistence` implements Synaphe v0.8.18 workflow storage on local SQLite files. Import `Synaphe.Persistence` for the SQLite adapter and `Synaphe.Storage` for the engine contract. The Stack lockfile pins the engine revision and dependencies.

Run `stack test` to build the package and exercise the shared laws on memory and SQLite, database integrity checks and process-interruption schedules. Once the toolchain and dependencies are installed, the tests use temporary local files and require no network services. Run `verification/review.sh` to exercise a review across three invocations of the downstream Haskell executable.

Read the [user guide](docs/user/README.md) for the example and the [SQLite storage contract](docs/developer/architecture/sqlite.md) for schema, transaction and recovery details.

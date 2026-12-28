# Synaphe Persistence architecture

The SQLite adapter implements the Synaphe v0.8.18 storage contract. See the [transaction and recovery guide](sqlite.md).

## Checkpoint boundary

[Synaphe](https://github.com/black-belt-badger/synaphe) defines what a run must remember and when work may resume. An adapter implements that contract and imports the relevant database driver. The engine calls the supplied operations. It never imports an adapter.

Memory and SQLite run the same engine conformance suite. Additional tests interrupt independent SQLite processes and check the recovered revision, receipt and dispatch authority.

Saving a checkpoint cannot guarantee a single external effect after a crash. The storage contract covers execution progress. Agent memory and approved research have their own owners, even if they share a database.

## Related repositories

| Repository | Responsibility |
| --- | --- |
| [synaphe](https://github.com/black-belt-badger/synaphe) | Workflow decisions, scheduling, suspension, recovery, checkpoint contract and Quint models |
| [synaphe-ai](https://github.com/black-belt-badger/synaphe-ai) | Agent behaviour, model and memory interfaces, tool requests and provider adapters |
| [synaphe-persistence](https://github.com/black-belt-badger/synaphe-persistence) | Checkpoint storage implementations and adapter conformance tests |
| [synaphe-demo](https://github.com/black-belt-badger/synaphe-demo) | Executables, application policy, business records and integration examples |

See the [engine architecture](https://github.com/black-belt-badger/synaphe/blob/main/docs/developer/architecture/README.md) for the dependency diagrams. This package depends on the public Synaphe engine.

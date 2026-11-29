# Regression suites

Run from the Weapons repository root:

```text
python tests/run_lua.py
node tests/run_js.mjs
```

Lua uses Lupa 2.8 / Lua 5.4; JavaScript uses Node 22. An existing local Lupa
installation can be supplied with `--lupa-dir <absolute-directory>`.

| Folder | Scope |
| --- | --- |
| `ammunition/` | Ledger policy, quantity carriers and ammunition contracts |
| `equipment/` | Creation, equipment transitions, utilities, attachments and repairs |
| `lifecycle/` | Death, logout, reconnect, orderly shutdown and restart |
| `commerce/` | Catalog, prices, packages and purchases |
| `ownership/` | Issuance, provenance, enrollment and movement authority |
| `diagnostics/` | Acceptance tooling and read-only observations |
| `research/` | Current regression checks for retained retired experiments and boundaries |
| `support/`, `models/` | Explicitly loaded fixtures and legacy standalone test helpers |
| `archive/` | Historical implementation snapshots; never automatically executed as suites |

Both runners discover subsystem suites recursively and exclude support, models
and archives. The Lua runner checks runtime syntax and the consolidated throwable
research syntax without starting it. Each Lua suite gets its own VM and retains
the repository root as its working directory, so fixture paths remain explicit.

`support/load_equipment_transition.lua` follows the production manifest order.
The composition contract checks inert module loading, unchanged registration
order, public recovery contract and absence of duplicate samplers/routes.
These modeled tests complement the focused live checks in the framework plan;
they do not certify live SQL, engine or concurrency behavior on their own.

# Repository guide

## Find the implementation

| Location | Responsibility |
| --- | --- |
| `configs/` | Shared runtime settings and server-only shop prices |
| `fxmanifest.lua` | Explicit load order and dependencies |
| `shared/definitions/` | Weapon, ammunition and attachment catalog |
| `shared/ammunition/` | Pure ledger validation and lifecycle contracts |
| `shared/equipment/` | Equipment, utility and throwable policies |
| `client/ammunition/` | Native materialization, transport and player actions |
| `client/equipment/` | Native equipment, maintenance and quantity carriers |
| `server/adapters/` | Core and Inventory boundaries |
| `server/services/ammunition/`, `server/services/equipment/` | Authoritative lifecycle and equipment orchestration |
| `server/services/equipment/transitions/` | Equipment coordinator, preparation, commit/rebuild adapters, UI, lifecycle, shutdown and wear components |
| `server/services/commerce/`, `server/services/ownership/` | Catalog, issuance and provenance |
| `client/diagnostics/`, `shared/diagnostics/`, `server/services/diagnostics/` | Gated acceptance tools |
| `tests/archive/throwable-research/{client,shared,server}/` | Consolidated retired experiments; excluded from normal runtime |
| `data/item_catalog.json` | Canonical item definitions |
| `scripts/build_item_catalog.py`, `sql/` | Generated current catalog installer |
| `diagnostics/` | Standalone optional operator diagnostics |
| `tests/{ammunition,equipment,lifecycle,commerce,ownership,diagnostics,research}/` | Current isolated Lua and JavaScript regression suites |
| `tests/archive/` | Historical implementations and retired test overlays |

Shared utility policies use `shared/equipment/utility/native_utility_policy.lua`
for common validation while retaining model-specific rules and error codes.
[structure-moves.json](structure-moves.json) records the 128 runtime relocations.
[test-research-moves.json](test-research-moves.json) records the subsequent test
and research moves. The 85-line `native_equipment_transition.lua` installs the
equipment components in the manifest's explicit order through a private context;
it exposes no new client authority or public export contract.

## Documentation

Framework contracts, operations, integration records and acceptance/research
history live in the [authoritative documentation index](https://github.com/FeatherFramework/feather-framework-docs/blob/main/feather-weapons/README.md).
This repository retains only [installation](equipment-installation.md), release
notes, source navigation and [SQL instructions](../sql/README.md).
The ongoing master plan records current implementation and live acceptance;
dated evidence is kept in the framework repository rather than duplicated here.

## Editor and test tooling

LuaLS uses `.luarc.json` and editor-only `.luals/` declarations for CFX, the
manifest DSL and Feather MySQL. None is loaded by the game. Test fixtures
deliberately redefine globals in isolated VMs, so `tests/` is excluded from
production workspace analysis. Run `python tests/run_lua.py` from the repository
root to check runtime/research syntax and all current isolated specs. Run
`node tests/run_js.mjs` for the JavaScript contracts; both runners recursively
discover subsystem files while excluding fixture/archive directories. Two intentional
method decorators have narrowly scoped duplicate-field diagnostic exceptions.

Documentation-only changes need no server deployment or restart. Runtime moves
must update the manifest, test loaders and downstream callers together.

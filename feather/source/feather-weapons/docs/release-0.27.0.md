# Weapons 0.27.0

Pair with Inventory **0.19.0**; existing Shops **0.5.0** remains compatible.

- Organize runtime files by ammunition, equipment, commerce, ownership and
  diagnostics. Consolidate retired research under the test archive.
- Split equipment transitions into focused modules and an 85-line composition
  entry point, preserving the public routes, exports and registration order.
- Move settings to `configs/` and keep operator values intact when upgrading.
- Synchronize 130 catalog definitions through Inventory before Weapons becomes
  ready. Generate clean-install SQL from the same canonical JSON catalog.
- Enable the five supported ammunition features by default. Explicit replicated
  zero overrides remain available; retired modes and diagnostics remain off.
- Correct lifecycle/null handling and native argument declarations. Group tests
  by subsystem and use recursive Lua/JavaScript runners; clear LuaLS diagnostics.
- Consolidate framework contracts, integration and acceptance evidence in
  [framework docs](https://github.com/FeatherFramework/feather-framework-docs/blob/main/feather-weapons/README.md).

Validation: 318 Lua specs, seven JavaScript contracts, the paired Inventory suite,
44 Shops scenarios and seven recipe tests passed locally. Focused live checks
passed equipment changes, matching balances at revision 123, Shops smoke 9/9,
orderly shutdown 1/1, guard teardown and ready Weapons/Shops restart with 130
catalog definitions synchronized. This is not a new fault/concurrency or
unconfirmed specialty-recovery certification.

Deploy the paired Inventory update with Weapons. Preserve operator settings,
receipts and owned instances. New runtime paths and manifest entries require
server-console `refresh` before starting Weapons; follow the reviewed exact-file
handoff. No schema migration, historical item conversion or database wipe is
required. Catalog-owned definition fields are updated by name; numeric item IDs
and owned instances are preserved.

Release preparation is local. After the user pushes both source changes, replace
the immutable reciprocal CI pins with those verified commits and rerun CI before
review/merge. Publish Inventory, then Weapons, then Recipe 2.5.0. Framework docs
go directly to main through the user. No publication is claimed here.

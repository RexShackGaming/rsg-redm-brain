# Equipment installation and updates

## Current defaults

The native host admits authenticated current characters through canonical
ownership, session and readiness gates. Keep development mode off for gameplay.
Weapons awaits Core and Inventory readiness; configuration start order alone
does not prove that dependencies are ready.

Supported Tomahawk quantities, Regular arrows, Regular knives, specialty arrows
and Poison knives default on in paired Weapons/Inventory code. No
`throwable-quantities.cfg` or enable convars are required. Optional replicated
zero overrides must be present before startup and match server/client policy:

```cfg
# Only include an override when deliberately disabling that feature.
# setr feather_throwable_quantities 0
# setr feather_regular_arrows 0
# setr feather_throwing_knife_quantities 0
# setr feather_special_arrows 0
# setr feather_poison_knives 0
```

Do not disable pools while saved quantities remain loaded. Retired exact-item
throwable modes stay disabled; diagnostics default off. Specialty-arrow recovery
remains uncredited until its native return type is confirmed.

## Files and database

- Preserve operator values in `configs/config.lua` and `configs/shop_config.lua`.
  Shared config loads first; shop config is server-only. Normal lifecycle wear
  uses the shipped `NativeAlphaLifecycleWearEnabled=true` setting.
- Install compatible Weapons, Inventory, Core, Character, Medical and Menu v2
  resources. Deploy paired contract changes together and follow the specific
  reviewed handoff for exact files and commands.
- For a clean alpha database, use [SQL installation](../sql/README.md). The recipe
  imports the current catalog after Inventory's schema. On startup, Weapons uses
  Inventory's `SynchronizeWeaponCatalog` to apply its 130 definitions atomically.
  Existing item IDs and owned instances are preserved; startup failures do not
  automatically retry economic mutations.
- Do not copy `.git`, `.luals`, tests, documentation or development dependencies
  to the running server. Legacy serialized items are not automatically converted.

## Updates and verification

Prepare active owners with server-console `WeaponNativePrepareStopAll`. Wait for
aggregate PASS and `WeaponNativeShutdownStatus` phase `ready` before stopping or
replacing the resource. Preserve configurations, receipts, provenance and reports.

Run server-console `refresh` before the required resource starts only when the
manifest, script list, dependencies or runtime files were added/moved. Existing
script edits do not require refresh. Removing startup convars needs a fresh
server process to verify their absence; removing lines does not clear live values.

After startup, `ShopReleaseContractSmokeTest` should pass 9/9. Check player F8
`weaponNativeStatus`, `weaponQuantityStatus`, `weaponKnifeQuantityStatus` and
`weaponArrowStatus`, then perform the focused live checks in the current handoff.

See [operations and current acceptance](https://github.com/FeatherFramework/feather-framework-docs/blob/main/feather-weapons/README.md)
for authoritative scope, contracts and historical evidence.

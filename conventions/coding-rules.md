# Coding rules

## Structure
- Folders: `client/`, `server/`, `shared/config.lua`, optional `server/sv_config.lua` (secrets, webhooks), `html/` (NUI), `locales/`, `server/database.lua` (table definitions), `install.sql` (manual installs only).
- Get the core with `local RSGCore = exports['rsg-core']:GetCoreObject()`.
- Config lives in `Config = {}` in `shared/config.lua`. Coords, timers, prices, rewards and toggles all go there.

## Naming
- Events: `<resource>:client:<action>` and `<resource>:server:<action>`
- Callbacks: `<resource>:server:<name>`. Use the rsg-core callback system (`RSGCore.Functions.CreateCallback` / `TriggerCallback` / `AwaitCallback`), never `lib.callback` (see `framework/rsg-core.md`)
- Locale keys: snake_case

## Performance
- Prefer locals to globals. Keep functions small and single-purpose.
- Be event-driven rather than polling. Use `Wait(0)` only when drawing or reading controls each frame. Distance-gate loops so they sleep longer when the player is far away.
- Cache the player ped, the core object and config.
- Register each event and usable item once.

## Lifecycle
- Track every spawned entity, blip, prompt, zone and thread, and clean them all up in `onResourceStop`.
- After spawning, call `SetModelAsNoLongerNeeded`.
- Spawn networked entities on the server where possible, and share them by netId or state bags.

## RedM specifics
- Don't use GTA V natives. Use RedM prompts, scenarios (`TaskStartScenarioInPlace`) and the RedM blip API.
- Prefer native names to raw `Citizen.InvokeNative(0x...)`. If you must use a hash, comment the native's name next to it.

## Database
- oxmysql with `?` params: `MySQL.query.await`, `MySQL.insert.await`, `MySQL.update.await`, `MySQL.scalar.await`, `MySQL.prepare.await`. Never concatenate SQL.
- Table definitions go in `server/database.lua`: a local `SCHEMA` list of `CREATE TABLE IF NOT EXISTS` statements plus an ensure function, run on start when `Config.AutoDatabase = true`. List it in `server_scripts` after `@oxmysql/lib/MySQL.lua` and before any file that uses it. When updating a script that defines its tables elsewhere or reads them from SQL, move them here.
- Never read `install.sql` at runtime (no `LoadResourceFile` on it). Automatic setup must work if the file is missing.
- Still ship `install.sql` with the same schema, for manual installs only (say so in its header comment). Keep it in sync with `server/database.lua`.

## Output
- Code must be complete and runnable, with no `-- logic here` placeholders.
- Split code blocks by file path.

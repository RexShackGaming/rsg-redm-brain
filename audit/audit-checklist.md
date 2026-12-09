# Audit checklist

Run these in order. `audit/ai-procedure.md` describes the report format.

## 1. Security (see conventions/security.md)
- [ ] No money or item changes in client files
- [ ] Every net event nil-checks `GetPlayer(src)`
- [ ] Every client argument is validated. Prices and rewards come from server config.
- [ ] Permission, job or grade checks on privileged events
- [ ] Server-side distance checks for location-based actions
- [ ] Cooldowns on reward events
- [ ] `CanAddItem` before `AddItem`, and the `RemoveMoney` result is checked
- [ ] NUI callbacks are re-validated on the server
- [ ] SQL uses `?` params only
- [ ] Table definitions are in `server/database.lua` with a `Config.AutoDatabase` toggle; nothing reads `install.sql` at runtime, and `install.sql` (manual installs only) matches

## 2. Notifications
- [ ] Every notification uses rsg-core (`RSGCore.Functions.Notify` / `RSGCore:Client:Notify`), no `lib.notify` / `ox_lib:notify`
- [ ] Every callback uses rsg-core (`CreateCallback` / `TriggerCallback` / `AwaitCallback`), no `lib.callback`

## 3. Locales
- [ ] No hard-coded player-facing strings. `locales/en.json` exists and `'@rsg-core/shared/locale.lua'` is in shared_scripts (not ox_lib).
- [ ] All 13 locale files exist (`en`, `de`, `el`, `es`, `fr`, `ja`, `nl`, `pl`, `pt-br`, `ro`, `ru`, `zh-cn`, `zh-tw`) with matching keys and placeholders

## 4. Environment
- [ ] No weathersync, rsg-horses, rsg-multijob or `RSGCore.Shared.Jobs` job definitions
- [ ] Targeting uses `exports['rsg-target']` with `rsg-target` in dependencies (not `exports.ox_target` / `ox_target`)
- [ ] Item names match `server/environment.md`

## 5. Lifecycle and performance
- [ ] Entities, blips, prompts and zones are removed on `onResourceStop`
- [ ] No unnecessary `Wait(0)` loops. Loops are distance-gated.

## 6. NUI
- [ ] Matches ui/design-standard.md (Roboto, monochrome palette, no vignette)
- [ ] `SetNuiFocus(false, false)` on close and on resource stop
- [ ] Push-to-talk works while the UI is open: focus goes through `applyNuiFocus()` with `SetNuiFocusKeepInput`, a per-frame whitelist of `Config.PushToTalkControls`, and `Config.AllowPushToTalkWhileOpen` (`patterns/nui-push-to-talk.md`). A bare `SetNuiFocus(true, true)` is a finding

## 7. Documentation (see conventions/documentation.md)
- [ ] `README.md` exists and is up to date: features, installation, config table, how to use, commands, locales, support footer
- [ ] `DOCS.md` exists and is up to date: architecture, exports/events/callbacks, examples, saving, security, database, owner how-tos, troubleshooting
- [ ] Nothing in either file refers to config options, exports, commands or items that no longer exist

## 8. Licence (see conventions/licensing.md)
- [ ] `LICENSE` holds the full, unmodified GPL v3 text (missing or altered: MEDIUM)
- [ ] `fxmanifest.lua` has `license 'GPL-3.0-or-later'`, our source files have the header, and `README.md` and `DOCS.md` have a License section (missing: LOW)
- [ ] Existing and third-party notices are kept, with third-party work listed under Credits
- [ ] No different licence, incompatibly or unknown licensed code or assets, or removed notices (HIGH: report and ask before changing)

---
title: "Settings"
description: "feather-settings for RedM: the PGUP player settings menu and the RegisterChoice client export for adding dropdown, arrow and slider preferences."
---

# Settings <Badge type="info" text="Client" />

`feather-settings` owns the player settings menu and its default `PGUP` key. Feature resources keep ownership and persistence of their own preferences; Settings only renders the controls. This page covers version `0.1.9` as declared in the resource manifest.

The built-in pages cover language (saved to the Core account, see [Locale](/api/Locale)), the PVP toggle from [PVP](/api/PVP), and session actions that run Character's `logout` and `savequit` commands. Changes apply immediately; there is no Save button.

## Installation

Settings depends on Core, [Menu v2](/api/Menu), PVP and Character. Start them first:

```cfg
ensure feather-core
ensure feather-menu-v2
ensure feather-pvp
ensure feather-character
ensure feather-settings
```

Keep the resource name `feather-settings`. After manifest changes, run `refresh` before restarting it.

## Configuration

`config.lua`:

| Setting | Default | Purpose |
| --- | --- | --- |
| `Config.Hotkey` | `0x446258B6` (PGUP) | Opens and closes the menu when another interface is not capturing input. |
| `Config.DefaultLocale` | `'en_us'` | Fallback language when no saved locale is available. |
| `Config.Languages` | `en_us`, `es`, `fr_fr`, `ro` | Language codes and labels offered on the language page. Each needs matching translations. |

## RegisterChoice

<Badge type="info" text="Client" />

```lua
local ok, reason = exports['feather-settings']:RegisterChoice(spec)
```

Adds a control to the Settings menu. Returns `true` on success, or `false` and a reason string. Registering an `id` your resource already owns replaces it; an `id` owned by another resource is rejected.

| Field | Type | Required | Description |
| --- | --- | --- | --- |
| `id` | string | yes | Unique ID, up to 100 characters of letters, digits, `.`, `_`, `:`, `-`. Prefix it with your resource name. |
| `ownerResource` | string | recommended | Pass `GetCurrentResourceName()`. Some client export paths lose the invoking resource, and registration fails if no owner can be found. |
| `label` | string | yes | Display label, up to 100 characters. |
| `control` | string | no | `'dropdown'` (default), `'arrows'` or `'slider'`. |
| `options` | table | dropdown, arrows | 2 to 20 `{ value, label, disabled? }` entries. `value` and `label` are strings up to 100 characters; values must be unique. |
| `min`, `max`, `step` | number | slider | Finite numbers, `min < max`, `step > 0`. |
| `initialValue` + `setEvent` | any, string | one accessor pair | Current value and the name of a local client event Settings triggers with the new value. Preferred for cross-resource use. |
| `getExport` + `setExport` | string | one accessor pair | Names of exports on your resource that read and write the value. |
| `getValue` + `setValue` | function | one accessor pair | Callbacks that read and write the value. |
| `group` | table | no | `{ key, label, order }`. Controls with the same group share a submenu. Without it, your controls go in a submenu named after your resource. |
| `order` | integer | no | Sort order inside the group, `-1000` to `1000`. Default `0`. |
| `disabled` | boolean | no | Show the control but block changes. |
| `maxVisibleOptions` | integer | no | Dropdown rows shown at once, clamped to 3 to 10. Default `6`. |
| `isVisible` | function | no | Return `true` to show the control. |

Settings checks that a new value is one of the options (or inside the slider range and on a step) before passing it on. Your resource must still validate, apply and save it. With an export or callback setter, returning `false` or throwing makes Settings re-read the displayed value. With `setEvent`, success only means the event was dispatched.

```lua
local mode = 'Temporary'

AddEventHandler('my-resource:settings:setDisplayMode', function(value)
    if value ~= 'Temporary' and value ~= 'Always' then return end
    mode = value
    -- save the preference your own way
end)

local ok, reason = exports['feather-settings']:RegisterChoice({
    id = 'my-resource:display-mode',
    ownerResource = GetCurrentResourceName(),
    label = 'Display Mode',
    control = 'arrows',
    group = { key = 'display', label = 'Display', order = 10 },
    options = {
        { value = 'Temporary', label = 'Temporary' },
        { value = 'Always', label = 'Always' }
    },
    initialValue = mode,
    setEvent = 'my-resource:settings:setDisplayMode'
})

if not ok then
    print(('settings choice rejected: %s'):format(reason))
end
```

Controls are removed automatically when your resource stops. If Settings restarts, register again.

## UnregisterChoice

<Badge type="info" text="Client" />

```lua
local removed = exports['feather-settings']:UnregisterChoice(id, GetCurrentResourceName())
```

Removes a control your resource registered. Returns `true` if it was removed, `false` if it did not exist or belongs to another resource.

## Menu layout

General and Session stay on the main page. Each provider group gets one button that opens its own submenu. Groups sort by `order`, then owner and key; controls sort by `order`, then `id`. Group keys are 1 to 64 identifier characters and labels 1 to 100 characters. Identical keys from different resources stay separate.

## Smoke test

Run `SettingsClientSmokeTest` in the client F8 console to check the live dependency contracts.

---
description: "feather-toolkit: named client exports for RedM with result envelopes, per-resource ownership, automatic cleanup, model and animation loading."
---

# Toolkit <Badge type="info" text="Client" />

`feather-toolkit` is the Feather resource for reusable client utilities: models, animation dictionaries, objects, peds, blips, controls, key listeners, prompts, 2D/3D text, clipboard and a queued progress bar. Every function is a named export that returns a result envelope, and every handle it creates belongs to the resource that asked for it.

This page covers the shared rules plus the small exports that do not have their own page. See also [Blips](/api/Blips), [Objects](/api/Objects), [Peds](/api/Pedestrians), [Prompts](/api/Prompts), [Render Text](/api/Render-Text), [Keys and Controls](/api/Keys) and [Progress Bar](/api/Progressbar).

## Installation

Add the resource to `server.cfg` before any resource that uses it:

```cfg
ensure feather-toolkit
```

The current release is version `0.3.0` and implements contract `1`.

## Calling convention

Call the named exports directly. There is no `initiate()` object and no compatibility bridge for the old `FeatherCore` API.

```lua
local result = exports['feather-toolkit']:LoadModel('p_package09')
if not result.ok then
    print(('LoadModel failed: %s (%s)'):format(result.code, result.message))
    return
end

print('Model hash', result.value.hash)
```

::: tip
`LoadModel`, `LoadAnimDict`, `CreateObject` and `CreatePed` wait for assets to stream in. Call them from inside a `CreateThread` or another coroutine.
:::

## Result envelopes

Every export returns one of two table shapes.

**Success**

```lua
{ ok = true, value = <table|number> }
```

**Failure**

```lua
{ ok = false, code = 'invalid_input', message = 'Model is invalid.', details = nil }
```

| Field | Type | Description |
| --- | --- | --- |
| `ok` | boolean | `true` on success, `false` on failure. |
| `value` | any | The result on success. Its shape is listed with each export. |
| `code` | string | Machine-readable error code on failure. |
| `message` | string | Human-readable error text on failure. |
| `details` | table or nil | Extra context. Only set by load timeouts (`{ model = hash }` or `{ dictionary = name }`). |

Error codes used by the toolkit:

| Code | Meaning |
| --- | --- |
| `invalid_input` | A required argument is missing, has the wrong type, or is out of range. |
| `unauthenticated` | The export could not identify a calling resource. Ownership-based exports must be called from another resource. |
| `not_found` | No handle exists for that id. It may already have been removed. |
| `forbidden` | The handle belongs to a different resource. |
| `create_failed` | The game native returned no handle. |
| `timeout` | A model or animation dictionary did not load before the timeout. |
| `limit_exceeded` | A key listener or progress queue limit was reached. |

Always branch on `result.ok` before reading `result.value`.

## Ownership and cleanup

Exports that create state record the calling resource (via `GetInvokingResource()`) as the owner and return a string id such as `entity:12`, `blip:3`, `key:7`, `prompt:2` or `progress:5`. Keep that id: it is what you pass to the matching remove, cancel or query export.

- Only the owning resource can remove, change or query a handle. Any other resource gets `forbidden`.
- When the owning resource stops, the toolkit releases everything it owns: objects and peds are deleted, blips and prompts are removed, key listeners are dropped and progress requests are cancelled (without running their callbacks).
- When `feather-toolkit` itself stops, all handles from all resources are released.

| Owned handle | Created by | Released by |
| --- | --- | --- |
| Object or ped (`entity:N`) | `CreateObject`, `CreatePed` | `RemoveEntity` |
| Blip (`blip:N`) | `CreateBlip` | `RemoveBlip` |
| Key listener (`key:N`) | `RegisterKeyListener` | `RemoveKeyListener` |
| Prompt (`prompt:N`) | `CreatePrompt` | `RemovePrompt` |
| Progress request (`progress:N`) | `StartProgress` | `CancelProgress`, or completion |

These exports keep no state and have no owner: `GetCapabilities`, `LoadModel`, `LoadAnimDict`, `ResolveControl`, `ShowPromptGroup`, `DrawText2D`, `DrawText3D` and `CopyToClipboard`.

## Configuration

`config.lua` in the toolkit resource holds the shared limits:

| Field | Default | Description |
| --- | --- | --- |
| `ModelTimeoutMs` | `10000` | Default model load timeout. |
| `AnimDictTimeoutMs` | `10000` | Default animation dictionary load timeout. |
| `MaxKeyListeners` | `128` | Maximum key listeners across all resources. |
| `Progress.MaxQueue` | `16` | Maximum progress requests (active plus queued). |
| `Progress.MinDurationMs` | `100` | Shortest allowed progress duration. |
| `Progress.MaxDurationMs` | `600000` | Longest allowed progress duration. |
| `Progress.MaxMessageLength` | `160` | Longest allowed progress message. |

## GetCapabilities

<Badge type="info" text="Client" /> <Badge type="info" text="Server" />

```lua
exports['feather-toolkit']:GetCapabilities()
```

Reports the toolkit version and the features it provides. Use it to check that the toolkit is running and supports what your resource needs.

**Returns** `value` with:

| Field | Type | Description |
| --- | --- | --- |
| `resource` | string | The toolkit resource name. |
| `contract` | number | Contract version, currently `1`. |
| `version` | string | Version from `fxmanifest.lua`, or `'0.0.0'` if missing. |
| `features` | table | Feature flags set to `1`. |

On the client, `features` contains `models`, `animations`, `entities`, `blips`, `keys`, `controls`, `prompts`, `render`, `clipboard` and `progress`. On the server it contains `clientUtilities`, `ownershipCleanup` and `progress`.

```lua
local caps = exports['feather-toolkit']:GetCapabilities()
if not caps.ok or caps.value.contract ~= 1 or caps.value.features.progress ~= 1 then
    print('feather-toolkit contract 1 with progress support is required')
    return
end
```

## LoadModel

```lua
exports['feather-toolkit']:LoadModel(model, timeoutMs)
```

Requests a model and waits until it is loaded or the timeout passes.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `model` | string or number | | Model name (hashed with `joaat`) or model hash. Must pass `IsModelValid`. |
| `timeoutMs` | number | `10000` | Wait limit in milliseconds, from `1` to `60000`. |

**Returns** `value = { hash = number }`.

**Errors** `invalid_input` for an invalid model or timeout, `timeout` (with `details.model`) if the model did not load in time.

`LoadModel` does not release the model. Call `SetModelAsNoLongerNeeded(hash)` once you have used it.

```lua
CreateThread(function()
    local loaded = exports['feather-toolkit']:LoadModel('a_c_horse_arabian_white', 5000)
    if not loaded.ok then
        print('Model load failed:', loaded.code)
        return
    end

    local hash = loaded.value.hash
    -- use the model with your own natives, then release it
    SetModelAsNoLongerNeeded(hash)
end)
```

::: info
[CreateObject](/api/Objects) and [CreatePed](/api/Pedestrians) load and release their model for you. Use `LoadModel` only when you call the spawn natives yourself.
:::

## LoadAnimDict

```lua
exports['feather-toolkit']:LoadAnimDict(dictionary, timeoutMs)
```

Requests an animation dictionary and waits until it is loaded or the timeout passes.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `dictionary` | string | | Dictionary name, 1 to 128 characters. |
| `timeoutMs` | number | `10000` | Wait limit in milliseconds, from `1` to `60000`. |

**Returns** `value = { dictionary = string, cached = boolean }`. `cached` is `true` when the dictionary was already loaded before the call.

**Errors** `invalid_input` for an invalid name or timeout, `timeout` (with `details.dictionary`) if it did not load in time.

```lua
CreateThread(function()
    local loaded = exports['feather-toolkit']:LoadAnimDict('my_anim_dictionary', 5000)
    if not loaded.ok then
        print('Animation dictionary failed:', loaded.code, loaded.message)
        return
    end

    -- loaded.value.dictionary is ready for TaskPlayAnim
    print('Loaded', loaded.value.dictionary, 'cached:', loaded.value.cached)
end)
```

## CopyToClipboard

```lua
exports['feather-toolkit']:CopyToClipboard(text)
```

Copies text to the player's system clipboard through the toolkit's NUI page.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `text` | any | | Converted with `tostring`. Must be 1 to 65536 characters. |

**Returns** `value = { copied = true, length = number }`.

**Errors** `invalid_input` for empty or oversized text.

A successful result means the copy request was sent to the NUI page. The toolkit does not confirm that the browser accepted it.

```lua
local coords = GetEntityCoords(PlayerPedId())
local text = ('vector3(%.2f, %.2f, %.2f)'):format(coords.x, coords.y, coords.z)

local result = exports['feather-toolkit']:CopyToClipboard(text)
if result.ok then
    print(('Copied %d characters'):format(result.value.length))
end
```

## Smoke-test commands

The toolkit registers commands to check that it is installed and working.

| Command | Where | What it checks |
| --- | --- | --- |
| `ToolkitServerContractSmokeTest` | Server console only | Server capabilities report contract `1` with client utilities, ownership cleanup and progress. |
| `ToolkitContractSmokeTest` | F8 | Capabilities, named control lookup, invalid model, animation and progress input rejection, prompt create/disable/remove, cross-resource denial and owner cleanup. |
| `ToolkitClipboardSmokeTest [text]` | F8 | Sends text (or a default string) to the clipboard. Paste it somewhere to confirm. |
| `ToolkitProgressSmokeTest` | F8 | Starts two progress bars and prints each outcome. The second should report `queued` and finish after the first. |

Each test prints one `PASS` or `FAIL` line per check and a final `done N/M passed` line.

## Not in Toolkit

- **Teleport, horses and wagons** are owned by their domain resources, not the toolkit.
- **No `initiate()` object.** Code that used `FeatherCore = exports['feather-core'].initiate()` has to move to the named exports above.
- **Old render helpers** such as markers, sprites and rectangles are not part of contract 1. Only text drawing is provided.

| Old API | Toolkit replacement |
| --- | --- |
| `FeatherCore.Blip:SetBlip` | `CreateBlip` / `RemoveBlip` |
| `FeatherCore.Object:Create` | `CreateObject` / `RemoveEntity` |
| `FeatherCore.Ped:Create` | `CreatePed` / `RemoveEntity` |
| `FeatherCore.Prompt:SetupPromptGroup` | `CreatePrompt` with `groupId`, then `ShowPromptGroup` |
| `FeatherCore.Render:DrawText` | `DrawText2D` / `DrawText3D` |
| `Feather.Keys:RegisterListener` | `RegisterKeyListener` / `RemoveKeyListener` |
| `Feather.KeyCodes['A']` | `ResolveControl('A')` |
| `progressbar.start` | `StartProgress` |

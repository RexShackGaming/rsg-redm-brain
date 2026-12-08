---
description: "feather-menu-v2 API for RedM: named client exports to build menus, pages and 23 element types, with tabs, steppers, key actions, themes and callbacks."
---

# Menu <Badge type="info" text="Client" /> <Badge type="warning" text="alpha" />

`feather-menu-v2` draws RedM menus from your resource's client-side Lua. It handles rendering, input and focus, validates every player interaction, and calls your Lua when the player changes something. What a change means (saving, permissions, gameplay) stays in your resource.

This page documents version `2.0.0-alpha.12`, which implements contract `1`.

## Choose a menu version

There are two menu resources. Use v2 for new work. Scripts already built on v1 keep using v1 until they are migrated.

| Your resource calls | Install | Docs |
| --- | --- | --- |
| `exports['feather-menu-v2']:CreateMenu(...)` and the other named exports | `feather-menu-v2` | This page |
| `exports['feather-menu']:initiate()` with `RegisterMenu` / `RegisterPage` / `RegisterElement` | `feather-menu` (legacy) | [Menu v1 (legacy)](/api/Menu-v1) |

- V2 is not a drop-in replacement. It has no `initiate()` and no menu or page objects, so installing v2 does not make a v1 script work.
- Both resources can run on the same server. Keep each under its original folder name and do not replace one with the other.
- Check a resource's `fxmanifest.lua` dependencies to see which one it needs. Remove `feather-menu` only after every script that uses it has been migrated (see [Migrating from v1](#migrating-from-v1)).
- V2 is still an alpha. Live RedM controller testing is an open release gate.

## Installation

Menu v2 is standalone. It does not depend on `feather-core`. The Feather recipe installs it from the prepared release zip into `resources/[feather]/feather-menu-v2`.

To install it by hand:

1. Download `feather-menu-v2.zip` from the [releases page](https://github.com/FeatherFramework/feather-menu-v2/releases). Use the release asset, not GitHub's source archive, which has no built UI.
2. Create a folder named `feather-menu-v2` in your resources directory and extract the zip into it. The zip has no enclosing folder: `fxmanifest.lua`, `client/` and `ui/` sit at its root.
3. Check that `feather-menu-v2/fxmanifest.lua` and `feather-menu-v2/ui/index.html` exist.
4. Start it before any resource that uses it:

```cfg
ensure feather-menu-v2
ensure my-resource

# Only if you still run resources built on the legacy API:
ensure feather-menu
```

Do not rename the folder. Server operators do not need Node.js or a frontend build.

The zip holds only runtime files. Its SHA-256 checksum is published next to it as `feather-menu-v2.zip.sha256`.

```text
feather-menu-v2/
  LICENSE
  fxmanifest.lua
  client/
    results.lua
    validation.lua
    main.lua
  ui/
    index.html
    assets/   (compiled JavaScript, CSS and fonts)
```

In your own resource, declare the dependency:

```lua
-- fxmanifest.lua
dependency 'feather-menu-v2'
client_script 'client.lua'
```

## Result envelopes

Every export except `IsInputCaptured` returns one of two shapes:

```lua
{ ok = true, value = { ... }, meta = { ... } }   -- meta is only present on some results
{ ok = false, code = 'invalid_input', message = 'spec.key must be 1-128 safe characters.', details = { path = 'spec.key' } }
```

| Field | Type | Description |
| --- | --- | --- |
| `ok` | boolean | `true` on success. |
| `value` | table | The result on success. Its shape is listed with each export. |
| `meta` | table or nil | Extra information. `RemoveElement` returns `{ idempotent = true }` when the element was already gone. |
| `code` | string | Machine-readable error code on failure. See [Error codes](#error-codes). |
| `message` | string | Readable explanation. |
| `details` | table or nil | Context such as `details.path`, which names the field that failed validation. |

Check `result.ok` before reading `result.value`. The examples on this page use a small helper that raises on failure, for use inside `pcall`:

```lua
local Menu = exports['feather-menu-v2']

local function Require(result)
    if not result.ok then
        error(('%s: %s'):format(result.code, result.message), 0)
    end
    return result.value
end
```

You can also handle an expected failure directly:

```lua
local result = Menu:OpenMenu(menuId, { replace = false })
if not result.ok then
    print(result.code, result.message)
    return
end
```

## Menus, pages and elements

| Term | Meaning |
| --- | --- |
| Menu | The window: position, size, theme, focus and its pages. |
| Page | One screen inside a menu. Only one page is visible at a time. |
| Element | One row: a heading, button, field, selector, image and so on. |
| Slot | Where an element sits on its page: `header`, scrolling `content`, or `footer`. |
| Key | Your stable name for a menu, page or element, such as `main` or `save-button`. |
| ID | The handle an export returns (`menuId`, `pageId`, `elementId`). Save it and pass it back. Do not build IDs yourself. |
| Callback | A Lua function called when the player interacts with an element. |

**Keys** are required when you create a menu, page or element. They are 1 to 128 ASCII letters, digits, `.`, `_`, `:`, `-` or `/`. A menu key is unique within your resource, a page key within its menu, and an element key within its page. Keys cannot be changed later.

**Ownership.** The calling resource owns every menu it creates. Another resource cannot update, open or close it (`forbidden`). When your resource stops, its menus and callbacks are removed automatically and focus is released.

**Definitions are copied.** Editing your original Lua table after `CreateMenu` or `AddElement` changes nothing. Use the update exports. Unknown fields are rejected with `invalid_input`, so a misspelled field fails instead of being ignored.

**Provider restarts.** If `feather-menu-v2` restarts, every menu is discarded and old IDs return `not_found`. Clear your saved IDs and rebuild:

```lua
AddEventHandler('onClientResourceStop', function(resource)
    if resource == 'feather-menu-v2' then menuId = nil end
end)
```

## Readiness and status

### AwaitReady

```lua
exports['feather-menu-v2']:AwaitReady(timeoutMs)
```

Waits until the menu UI has loaded. Call it from a thread (it yields) before your first `OpenMenu`.

| Parameter | Type | Description |
| --- | --- | --- |
| `timeoutMs` | number | How long to wait, 0 to 30000 ms. `0` checks once without waiting. |

Returns the same value as `GetHealth` on success. Fails with `timeout` if the wait expired, or `not_ready` when called with `0` before the UI is ready.

```lua
CreateThread(function()
    local ready = Menu:AwaitReady(5000)
    if not ready.ok then
        print('Menu UI not ready:', ready.code)
        return
    end
end)
```

### GetCapabilities

```lua
exports['feather-menu-v2']:GetCapabilities()
```

Returns `{ resource, contract, version, state, features }`. `contract` is `1`; `state` is `'ready'` or `'starting'`; `features` is a table of supported feature names (such as `tabs`, `stepper`, `dropdowns`, `browserGamepad`) mapped to their contract number.

### GetHealth

```lua
exports['feather-menu-v2']:GetHealth()
```

Returns `{ state, uiReady, menuCount, activeMenuId, pendingAcknowledgements }`. `pendingAcknowledgements` counts open menus whose latest change the UI has not yet confirmed.

### IsInputCaptured

```lua
exports['feather-menu-v2']:IsInputCaptured()
```

Returns a plain boolean, not an envelope: `true` while any Menu v2 menu holds keyboard or cursor focus. Use it before opening a competing interface from a hotkey.

```lua
if exports['feather-menu-v2']:IsInputCaptured() then return end
```

## Create and manage menus

### CreateMenu

```lua
exports['feather-menu-v2']:CreateMenu(spec)
```

Creates a closed menu. Returns `{ menuId }`. Fails with `conflict` if your resource already has a menu with that key.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `key` | string | required | Stable menu name. Cannot be changed. |
| `draggable` | boolean | `true` | Allow dragging by the top header region. |
| `resizable` | boolean | `false` | Show a resize grip. |
| `closable` | boolean | `true` | Show Close and let the player close with Escape or controller Back. Your code can always call `CloseMenu`. |
| `persistPosition` | boolean | `true` | Remember the dragged position across closes. |
| `persistSize` | boolean | `true` | Remember a resized size across closes when `resizable` is on. |
| `controller` | boolean | `true` | Enable browser gamepad input for this menu. |
| `position` | table | `{ x = '50%', y = '50%' }` | Initial position. See [Size, position and theme](#size-position-and-theme). |
| `size` | table | see below | Width, height and breakpoints. |
| `theme` | table | Redemption | Colors, radius and font. |
| `focus` | table | `{ keyboard = true, cursor = true }` | Default focus for `OpenMenu`. |

Remembered position and size are stored locally in the browser, keyed by menu ID. They are cleared when the menu is destroyed or its owner stops. Setting `persistPosition` or `persistSize` to `false` stops the menu from reading and writing them but does not erase values already stored. They are not database persistence.

```lua
local menuId = Require(Menu:CreateMenu({
    key = 'stable',
    closable = true,
    size = { width = '32rem', maxHeight = '85vh' },
    theme = { preset = 'redemption', accent = '#a73732' },
})).menuId
```

### UpdateMenu

```lua
exports['feather-menu-v2']:UpdateMenu(menuId, changes)
```

Changes menu configuration (any `CreateMenu` field except `key`). Nested tables merge. Returns `{ revision }`.

```lua
Require(Menu:UpdateMenu(menuId, { resizable = true, theme = { accent = '#315b85' } }))
```

### OpenMenu

```lua
exports['feather-menu-v2']:OpenMenu(menuId, options)
```

Shows the menu and gives it focus. Returns `{ menuId, pageId }`.

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `pageId` | string | last active page, then first page | Page to show. |
| `keyboard` | boolean | `menu.focus.keyboard` | NUI keyboard focus for this open. |
| `cursor` | boolean | `menu.focus.cursor` | NUI cursor focus for this open. |
| `replace` | boolean | `true` | Close any other open v2 menu first. With `false`, fails with `focus_unavailable` instead. |
| `sound` | table | none | `{ action, soundset }` frontend sound to play. |

Only one v2 menu holds focus at a time. This does not coordinate focus with other NUI resources or the legacy menu.

Fails with `not_ready` before the UI has loaded, and `invalid_state` if the menu has no pages.

```lua
Require(Menu:OpenMenu(menuId, { pageId = mainPageId }))
```

Sound identifiers are 1 to 128 letters, digits, underscores or hyphens. They are validated for format only; the resource cannot check that the sound exists in your game build. Lua plays them as RedM frontend sounds. There is no option for a sound file or URL.

### CloseMenu

```lua
exports['feather-menu-v2']:CloseMenu(menuId, options)
```

Hides the menu and releases focus. `options` accepts only `sound`. Returns `{ menuId }`. Calling it on a closed menu is safe.

### SetMenuFocus

```lua
exports['feather-menu-v2']:SetMenuFocus(menuId, options)
```

Changes keyboard and cursor focus without hiding the menu, for example to hand input back to the game briefly. The menu must be open and active (`invalid_state` otherwise). Returns `{ keyboard, cursor }`. While both are `false`, gameplay controls are no longer suppressed. Your resource must restore focus itself.

| Option | Type | Description |
| --- | --- | --- |
| `keyboard` | boolean | NUI keyboard focus. |
| `cursor` | boolean | NUI cursor focus. |

```lua
Require(Menu:SetMenuFocus(menuId, { keyboard = false, cursor = false }))
-- ... later
Require(Menu:SetMenuFocus(menuId, { keyboard = true, cursor = true }))
```

### DestroyMenu and DestroyOwnedMenus

```lua
exports['feather-menu-v2']:DestroyMenu(menuId)
exports['feather-menu-v2']:DestroyOwnedMenus()
```

`DestroyMenu` closes the menu and deletes its definition, callbacks and cached UI state. Returns `{ destroyed = true }`; a later call returns `not_found`. `DestroyOwnedMenus` does the same for every menu your resource owns and returns `{ removed }`, the number deleted.

### GetMenuState

```lua
exports['feather-menu-v2']:GetMenuState(menuId)
```

Returns a copy of the menu: `{ menuId, key, revision, config, pages, activePageId, open, navigation, keys, focus }`. Each entry in `pages` holds `{ pageId, key, config, elements }`, and each element holds `{ elementId, key, type, data }`. Changing the returned table does not change the menu.

### SyncMenu

```lua
exports['feather-menu-v2']:SyncMenu(menuId)
```

Sends the full menu state to the UI again. Returns `{ revision }`. Use it when diagnosing a display that looks out of date, not on a timer.

::: details How updates reach the screen
Lua holds the authoritative menu state. An export that succeeds means Lua accepted the change, not that a frame has been drawn. Each change raises the menu revision and is sent to the UI, which acknowledges it. If the UI cannot apply a change, it asks Lua for the full state. If an open menu's acknowledgement is missing after two seconds, the full state is sent again, at most three times.
:::

## Size, position and theme

Lengths are non-negative strings with a unit: `px` (up to 8192), `rem` (up to 512), `%`, `vw` or `vh` (up to 100). `calc()` and other CSS expressions are not accepted. Only `size.height` and `size.minHeight` also accept `'auto'`. Keep each minimum below its maximum; the browser resolves the final layout.

**Position**

| Field | Default | Description |
| --- | --- | --- |
| `x` | `'50%'` | Horizontal position. |
| `y` | `'50%'` | Vertical position. |
| `anchor` | `'center'` | `'center'` places the menu's center at `x`/`y`. `'top-left'` places its top-left corner there, so the top edge stays put when content grows. |

```lua
Menu:CreateMenu({
    key = 'corner-menu',
    position = { x = '3%', y = '3%', anchor = 'top-left' },
    persistPosition = false, -- always reopen at this position
})
```

With `persistPosition = true`, a position the player dragged to overrides the configured one.

**Size**

| Field | Default | Description |
| --- | --- | --- |
| `width` | `'32rem'` | Base width. |
| `height` | `'auto'` | Grows with content until capped. |
| `minWidth` | `'18rem'` | Smallest width. |
| `maxWidth` | `'90vw'` | Largest width. |
| `minHeight` | `'auto'` | Smallest height. |
| `maxHeight` | `'85vh'` | Height cap; content scrolls beyond it. |
| `breakpoints` | none | Table with string keys `'720'`, `'1080'`, `'1440'`, `'2160'`, each a width. |

When `breakpoints` is set, missing entries use `size.width` if given, otherwise 28, 32, 36 and 40rem. A remembered manual resize wins while resizing is enabled.

```lua
Require(Menu:UpdateMenu(menuId, {
    size = {
        minWidth = '22rem', maxWidth = '90vw', maxHeight = '85vh',
        breakpoints = { ['720'] = '25rem', ['1080'] = '30rem', ['1440'] = '34rem', ['2160'] = '40rem' },
    },
}))
```

**Theme**

| Field | Default | Description |
| --- | --- | --- |
| `preset` | `'redemption'` | The only preset. |
| `accent` | `'#a73732'` | Accent and selected-control color. |
| `background` | `'rgba(22, 17, 14, .96)'` | Menu background. Also used for dropdown lists, which default to the more opaque `'rgba(22, 17, 14, .99)'` when this is omitted. |
| `panel` | `'rgba(255, 255, 255, .055)'` | Control panels. |
| `text` | `'#f6eee3'` | Primary text. |
| `muted` | `'#c8b9a5'` | Secondary text. |
| `radius` | `'8px'` | Corner radius (a length). |
| `fontFamily` | `'rdr'` | One of the bundled fonts `'rdr'` (RDRLino), `'RDRLino'`, `'RDRGothica'`, `'RDRCatalogueBold'`, `'HapnaSlabSerif'`, `'Redemption'`, `'WWI'`, `'Cherolina'`, `'AncientAd'`, or a system stack `'Georgia, serif'`, `'Arial, sans-serif'`, `'monospace'`. |

Colors accept hex (`#abc`, `#abcd`, `#aabbcc`, `#aabbccdd`), `rgb(r, g, b)`, `rgba(r, g, b, a)`, `transparent`, `black` or `white`. RGB channels are integers from 0 to 255 and alpha is from 0 to 1. Remote fonts, stylesheets and CSS URLs are not supported. Fonts are bundled and load locally.

```lua
theme = { preset = 'redemption', accent = '#315b85', radius = '4px', fontFamily = 'RDRGothica' }
```

## Pages

### CreatePage

```lua
exports['feather-menu-v2']:CreatePage(menuId, spec)
```

Adds a page. `spec` supports only `key`; headings and other content are elements. Returns `{ pageId }`. Fails with `conflict` on a duplicate key.

```lua
local mainPageId = Require(Menu:CreatePage(menuId, { key = 'main' })).pageId
```

`UpdatePage(menuId, pageId, changes)` also exists and returns `{ revision }`, but `key` is the only page field and it cannot change. Change page content through elements.

### NavigateToPage

```lua
exports['feather-menu-v2']:NavigateToPage(menuId, pageId)
```

Makes a page active without rebuilding the menu. Returns `{ pageId, revision }`. While the menu stays open, each page keeps its unsaved field drafts, last focused control and scroll position.

A field's draft is restored only if its `value` was not changed while the player was on another page. Removing an element or page discards its saved UI state, and closing or destroying the menu discards all of it. Commit edits to your own resource before closing if they must survive.

### DestroyPage

```lua
exports['feather-menu-v2']:DestroyPage(menuId, pageId, fallbackPageId)
```

Deletes a page and its elements. Returns `{ destroyed = true, revision }`. Deleting the active page requires `fallbackPageId`, a different existing page to switch to (`conflict` otherwise). The page is also removed from navigation; removing the last navigation entry clears navigation.

## Elements

### AddElement

```lua
exports['feather-menu-v2']:AddElement(menuId, pageId, elementType, spec, callback)
```

Adds an element to the end of a page. Returns `{ elementId }`.

| Parameter | Type | Description |
| --- | --- | --- |
| `menuId` | string | Menu ID from `CreateMenu`. |
| `pageId` | string | Page ID from `CreatePage`. |
| `elementType` | string | One of the [element types](#element-types). Anything else fails with `unsupported_element`. |
| `spec` | table | Common fields plus the type's own fields. |
| `callback` | function | Optional. Called with an [event table](#callbacks) when the player interacts. |

```lua
local saveId = Require(Menu:AddElement(menuId, mainPageId, 'button', {
    key = 'save', label = 'Save', slot = 'footer',
}, function(event)
    print('Save pressed on', event.pageId)
end)).elementId
```

**Common fields**

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `key` | string | required | Unique within the page. |
| `slot` | string | `'content'` | `'header'`, `'content'` or `'footer'`. |
| `row` | string | none | Consecutive elements with the same row key sit side by side at equal width. Rows stack on narrow menus. |
| `section` | string | none | Key of an `accordion` already added to this page. The element is placed inside it. Content slot only. |
| `label` | string | none | Visible label, up to 256 bytes. |
| `disabled` | boolean | `false` | Block interaction. |
| `persist` | boolean | `true` | Store the value from a `change` event in the menu state before calling your callback. See [Callbacks](#callbacks). |

Elements with player interaction (`button`, `toggle`, `checkbox`, `arrows`, `dropdown`, `radio`, `colorpicker`, `gridslider`, `pagearrows`, `imagebox`, `imageboxcontainer`) also accept `sound = { action, soundset }`, played after an accepted interaction and a successful callback. `input`, `textarea`, `number`, `slider`, `accordion` and the display-only elements reject `sound`.

Definitions may nest at most six levels deep, hold at most 4096 fields, and encode to at most 64 KiB of JSON. Any string in a definition is at most 4096 bytes; many fields have a lower limit, listed with each type. Values must be strings, finite numbers, booleans, tables or nil. Put functions in the `callback` argument only.

```lua
-- Three dropdowns on one row
Menu:AddElement(menuId, pageId, 'dropdown', { key = 'month', row = 'birthday', label = 'Month', value = 1, options = months })
Menu:AddElement(menuId, pageId, 'dropdown', { key = 'day', row = 'birthday', label = 'Day', value = 1, options = days })
Menu:AddElement(menuId, pageId, 'dropdown', { key = 'year', row = 'birthday', label = 'Year', value = 1874, options = years })
```

### UpdateElement

```lua
exports['feather-menu-v2']:UpdateElement(menuId, pageId, elementId, changes)
```

Changes an element's fields on an active or inactive page. Returns `{ revision }`. The element keeps its ID and callback; `key` and type cannot change.

- Nested tables merge.
- Arrays (`options`, `items`) replace the old array completely.
- A `nil` field means "not given". It does not remove a setting. Reset by sending an explicit value, or remove and re-add the element.
- The merged result is validated as a whole. To change a choice list, send the new `options` and a matching `value` together.
- Changing a label or other field leaves the player's unsaved draft and focus in place. Changing `value` replaces the draft.

```lua
Require(Menu:UpdateElement(menuId, pageId, townId, {
    options = { { value = 'rhodes', label = 'Rhodes' } },
    value = 'rhodes',
}))
```

### SetElementValue

```lua
exports['feather-menu-v2']:SetElementValue(menuId, pageId, elementId, value)
```

Shorthand for `UpdateElement(..., { value = value })`. Returns `{ revision }`. Use the value type the element expects. For `pagearrows`, update `current` with `UpdateElement` instead.

```lua
Require(Menu:SetElementValue(menuId, pageId, progressId, 75))
```

### RemoveElement

```lua
exports['feather-menu-v2']:RemoveElement(menuId, pageId, elementId)
```

Removes an element and its callback. Returns `{ removed = true }`, or `{ removed = false }` with `meta.idempotent = true` if it was already gone.

### FocusElement

```lua
exports['feather-menu-v2']:FocusElement(menuId, pageId, elementId)
```

Moves keyboard focus to an element. The menu must be open on that page (`invalid_state` otherwise). Returns `{ elementId }`.

### ApplyPatch

```lua
exports['feather-menu-v2']:ApplyPatch(menuId, operations)
```

Applies several element updates atomically: every operation is validated first, and if any fails, none apply. Returns `{ revision, applied }`.

| Field | Type | Description |
| --- | --- | --- |
| `op` | string | Must be `'updateElement'`. |
| `pageId` | string | Page of the element. |
| `elementId` | string | Element to update. Each element may appear only once per patch (`conflict` otherwise). |
| `changes` | table | Same as `UpdateElement`. |

A patch holds 1 to 256 operations and encodes to at most 256 KiB.

```lua
Require(Menu:ApplyPatch(menuId, {
    { op = 'updateElement', pageId = pageId, elementId = titleId, changes = { value = 'Ajustes' } },
    { op = 'updateElement', pageId = pageId, elementId = saveId, changes = { label = 'Guardar' } },
}))
```

Menu v2 does not load language files. Translate strings in your resource and send the results, for example with one `ApplyPatch`.

## Element types

Each type accepts the common fields above plus the fields listed. String limits are in UTF-8 bytes, so accented and non-Latin text uses more than one byte per character.

| Type | Purpose | Callback action |
| --- | --- | --- |
| `header` | Large heading | none |
| `subheader` | Smaller heading | none |
| `line` | Horizontal separator | none |
| `bottomline` | Footer separator | none |
| `textdisplay` | Read-only text | none |
| `spacer` | Empty vertical space | none |
| `progress` | Read-only progress bar | none |
| `button` | Action | `activate` |
| `input` | One line of text | `change` |
| `textarea` | Multi-line text | `change` |
| `number` | Numeric entry | `change` |
| `slider` | One-axis range | `change` |
| `arrows` | Cycle through options | `change` |
| `toggle` | On/off switch | `change` |
| `checkbox` | Boolean checkbox | `change` |
| `dropdown` | Overlay selector | `change` |
| `radio` | Visible single choice | `change` |
| `colorpicker` | Fixed palette of swatches | `change` |
| `gridslider` | Two-axis control | `change` |
| `pagearrows` | Previous/next counter | `previous` / `next` |
| `imagebox` | Clickable image | `activate` |
| `imageboxcontainer` | Grid of clickable images | `child` |
| `accordion` | Collapsible section | `change` (only with `notify = true`) |

`html` is not supported: text is always rendered as text. `datepicker` is not supported.

The snippets below assume an `Add` helper:

```lua
local function Add(elementType, spec, callback)
    return Require(Menu:AddElement(menuId, pageId, elementType, spec, callback)).elementId
end
```

### header, subheader and textdisplay

| Field | Type | Description |
| --- | --- | --- |
| `value` | string | Text. Up to 512 bytes for `header`/`subheader`, 4096 for `textdisplay`. Default empty. |

Text is escaped, never interpreted as HTML.

```lua
Add('header', { key = 'title', value = 'Character Settings', slot = 'header' })
Add('subheader', { key = 'appearance-title', value = 'Appearance' })
Add('textdisplay', { key = 'help', value = 'Choose your preferred settings below.' })
```

### line, bottomline and spacer

`line` and `bottomline` take no extra fields. Set `slot = 'footer'` on `bottomline` to place it in the footer. `spacer` takes `size`: `'small'`, `'medium'` (default) or `'large'`.

```lua
Add('line', { key = 'separator' })
Add('bottomline', { key = 'footer-line', slot = 'footer' })
Add('spacer', { key = 'gap', size = 'small' })
```

### button

| Field | Type | Description |
| --- | --- | --- |
| `value` | any | Optional payload passed back as `event.value`. It always comes from your definition, never from the client. |
| `description` | string | Smaller subdued text under the label, up to 512 bytes. |
| `busy` | boolean | Show a busy state and reject clicks until cleared. |
| `busyLabel` | string | Label shown while `busy` is `true`, up to 256 bytes. |
| `confirm` | table | Ask for confirmation before the callback runs. Requires `title`, `message`, `confirmLabel` and `cancelLabel`, each 1 to 512 bytes. |
| `sound` | table | `{ action, soundset }`. |

A button ignores repeat clicks until its previous click is acknowledged. For work that outlives the callback (such as waiting on the server), set `busy = true` with `UpdateElement` and clear it when the work finishes.

```lua
local sellId
sellId = Add('button', {
    key = 'sell', label = 'Sell horse', value = 'horse-1',
    description = 'You will receive the listed price.',
    confirm = { title = 'Sell horse?', message = 'This cannot be undone.', confirmLabel = 'Sell', cancelLabel = 'Cancel' },
}, function(event)
    Require(Menu:UpdateElement(menuId, pageId, sellId, { busy = true, busyLabel = 'Selling...' }))
    TriggerServerEvent('my-stable:sell', event.value)
end)
```

The confirmation dialog starts with Cancel focused. Escape, leaving the page or destroying the menu cancels without calling your callback. Confirmation is only UI intent: enforce permissions on the server.

### input and textarea

| Field | Type | Description |
| --- | --- | --- |
| `value` | string | Current text. Up to 512 bytes (`input`) or 4096 (`textarea`). Default empty. |
| `placeholder` | string | Shown while empty, up to 256 bytes. |
| `maxLength` | integer | 1 to 512 (`input`) or 1 to 4096 (`textarea`). |
| `rows` | integer | `textarea` only. 1 to 20, default 4. |
| `error` | string | Message shown under the field, up to 512 bytes. Send `''` to clear it. |

The callback fires with a string when the edit is committed, usually when the field loses focus. Typing is a local draft until then.

The browser counts characters for `maxLength`, but Lua checks both `maxLength` and the 512 or 4096 limit in bytes. Accented or non-Latin text that the browser allowed can still be rejected.

```lua
local nameId
nameId = Add('input', { key = 'first-name', label = 'First name', value = '', placeholder = 'Arthur', maxLength = 40 }, function(event)
    local problem = #event.value < 2 and 'Enter at least 2 characters.' or ''
    Require(Menu:UpdateElement(menuId, pageId, nameId, { error = problem }))
end)

Add('textarea', { key = 'bio', label = 'Biography', value = '', rows = 5, maxLength = 1000 }, function(event)
    print('Biography:', event.value)
end)
```

### number

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `value` | number | `min` | Current value. |
| `min` | number | `0` | Lowest value. |
| `max` | number | `100` | Highest value. |
| `step` | number | `1` | Increment for the stepper buttons and arrow keys. Must be positive. |
| `placeholder` | string | none | Up to 256 bytes. |
| `error` | string | none | Message under the field. |

On commit, the entry is clamped to `min`/`max`. An empty or invalid entry restores the previous value without a callback. Typed values are not rounded to `step`.

```lua
Add('number', { key = 'age', label = 'Age', value = 30, min = 18, max = 99, step = 1 }, function(event)
    print('Age:', event.value)
end)
```

### slider

Same `value`, `min`, `max` and `step` fields and defaults as `number`. The callback fires with a number while the player drags.

```lua
Add('slider', { key = 'volume', label = 'Volume', value = 50, min = 0, max = 100, step = 5 }, function(event)
    print('Volume:', event.value)
end)
```

### progress

Read-only bar with `value` (default `min`), `min` (`0`), `max` (`100`), optional `step`, and `text` (up to 256 bytes) to replace the default percentage. Update it with `SetElementValue`.

```lua
local progressId = Add('progress', { key = 'loading', label = 'Loading', value = 25, text = 'Preparing character...' })
Require(Menu:SetElementValue(menuId, pageId, progressId, 75))
```

### toggle and checkbox

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `value` | boolean | `false` | Current state. |
| `onLabel` | string | `'On'` | Text for the on state, up to 64 bytes. |
| `offLabel` | string | `'Off'` | Text for the off state, up to 64 bytes. |

The callback receives `true` or `false`. `checkbox` behaves the same but exposes checkbox semantics to assistive tools.

```lua
Add('toggle', { key = 'show-hud', label = 'Show HUD', value = true, onLabel = 'Visible', offLabel = 'Hidden' }, function(event)
    print('HUD:', event.value)
end)
```

### Choice elements: arrows, dropdown, radio, colorpicker

All four require `value` and `options`.

- `options` is an array of 1 to 500 entries. An entry is either a scalar (`'Small'`, used as both value and label) or a table `{ value, label, text, disabled }`. `label` and `text` (fallback label) are up to 256 bytes.
- Option values must be unique strings, finite numbers or booleans. String values are up to 256 bytes.
- `value` must exactly match an option value, including type: `1` and `'1'` are different.
- The callback receives the selected option's value. Disabled options cannot be chosen.

Empty option lists are rejected. While loading options, show a `textdisplay` or a single disabled placeholder option, then update `options` and `value` together.

**arrows** cycles left and right, wrapping at both ends and skipping disabled options.

```lua
Add('arrows', { key = 'weather', label = 'Weather', value = 'Sunny', options = { 'Sunny', 'Cloudy', 'Rain' } }, function(event)
    print('Weather:', event.value)
end)
```

**dropdown** opens an overlay list. Extra fields: `placeholder` and `emptyText` (up to 256 bytes each, display fallbacks only) and `maxVisibleOptions` (integer 3 to 10, default 6). More rows scroll inside the overlay without growing the menu.

```lua
Add('dropdown', {
    key = 'town', label = 'Home town', value = 'valentine', maxVisibleOptions = 6,
    options = {
        { value = 'valentine', label = 'Valentine' },
        { value = 'rhodes', label = 'Rhodes' },
        { value = 'locked', label = 'Unavailable', disabled = true },
    },
}, function(event)
    print('Town:', event.value)
end)
```

**radio** shows every option at once.

```lua
Add('radio', {
    key = 'camp-style', label = 'Camp style', value = 'quiet',
    options = { { value = 'quiet', label = 'Quiet' }, { value = 'social', label = 'Social' } },
})
```

**colorpicker** shows a fixed palette. Options may also have `color`, the swatch color. If `color` is omitted, `value` must itself be a valid [theme color](#size-position-and-theme). It is not a free-form color dialog.

```lua
Add('colorpicker', {
    key = 'accent', label = 'Accent color', value = 'red',
    options = {
        { value = 'red', label = 'Red', color = '#a73732' },
        { value = 'blue', label = 'Blue', color = '#315b85' },
    },
}, function(event)
    print('Color:', event.value)
end)
```

### gridslider

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `value` | table | required | `{ x, y }`, each between `0` and its axis maximum. |
| `maxx` | number | `1` | Maximum x. Must be positive. |
| `maxy` | number | `1` | Maximum y. Must be positive. |
| `step` | number | 1/100 of each max | Keyboard/controller increment for both axes. |
| `stepx`, `stepy` | number | `step` | Per-axis increments. |

Dragging with the pointer is smooth and local; releasing sends one `change` with `{ x, y }`. If the drag is cancelled by the browser, the control returns to the current value and nothing is sent. Keyboard and controller moves send a change per step. Larger `y` values are lower on the grid.

```lua
Add('gridslider', { key = 'face-shape', label = 'Face shape', value = { x = 0.5, y = 0.5 }, maxx = 1, maxy = 1, step = 0.05 }, function(event)
    print('X:', event.value.x, 'Y:', event.value.y)
end)
```

### pagearrows

Requires integer `current` and `total` with `1 <= current <= total`. The callback receives action `previous` with value `-1` (accepted only when `current > 1`) or `next` with value `1` (only when `current < total`). It does not change pages or update its own counter. Your resource does that.

```lua
local current, counterId = 1, nil
counterId = Add('pagearrows', { key = 'catalog-page', current = current, total = 5 }, function(event)
    current = current + event.value
    Require(Menu:UpdateElement(menuId, pageId, counterId, { current = current }))
    -- load catalog entries for `current` here
end)
```

### imagebox

| Field | Type | Description |
| --- | --- | --- |
| `image` | string | Required (or the alias `img`). Image path, see below. |
| `alt` | string | Alternative text, up to 256 bytes. |
| `value` | any | Payload passed back as `event.value`. |
| `width`, `height` | string | Length or `'auto'`. |
| `aspectRatio` | string | Such as `'16/9'`; each side positive and at most 100. |
| `objectFit` | string | `'cover'`, `'contain'`, `'fill'`, `'none'` or `'scale-down'`. |

`label` appears under the image. The callback action is `activate`.

Images must be a relative path or `https://cfx-nui-RESOURCE/path`, using letters, digits, `_`, `-`, `.` and `/` (up to 2048 bytes). Remote URLs, `data:` URLs, `..`, spaces and query strings are rejected, so do not use spaces in image file names. A relative path resolves against Menu v2's own UI page and only works for files listed in Menu v2's manifest, so prefer the `cfx-nui-` URL of your own resource. Put the image in your own resource and list it in that resource's manifest:

```lua
-- fxmanifest.lua of your resource
files { 'images/*.png' }
```

```lua
Add('imagebox', {
    key = 'horse', label = 'View horse', alt = 'Brown horse', value = 'horse-1',
    image = 'https://cfx-nui-my-resource/images/horse.png',
    width = '16rem', height = '10rem', objectFit = 'cover',
}, function(event)
    print('Selected:', event.value)
end)
```

### imageboxcontainer

Requires `items`, an array of 1 to 100 children. Each child takes `value` (required, a unique string, number or boolean), `image` or `img` (required), and optional `key`, `label`, `alt`, `disabled`, `width`, `height`, `aspectRatio` and `objectFit`. Disabling the container disables every child.

The callback action is `child`. `event.value` is the child's value and `event.meta.child` is a copy of that child's definition.

```lua
Add('imageboxcontainer', {
    key = 'coats',
    items = {
        { key = 'brown', value = 'brown', label = 'Brown', image = 'https://cfx-nui-my-resource/images/brown.png', width = '100%', height = '7rem', objectFit = 'cover' },
        { key = 'white', value = 'white', label = 'White', image = 'https://cfx-nui-my-resource/images/white.png', width = '100%', height = '7rem', objectFit = 'cover' },
    },
}, function(event)
    print('Coat:', event.value, event.meta.child.label)
end)
```

### accordion

A collapsible section. Other content elements join it with `section = '<accordion key>'`; add the accordion first.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `label` | string | required | Section title. |
| `value` | boolean | collapsed | `true` starts expanded; `false` or omitted starts collapsed. |
| `notify` | boolean | `false` | Send a `change` callback with the open state when toggled. Otherwise opening and closing is local UI state. |
| `labelAlign` | string | `'left'` | `'left'` or `'center'`. |
| `selected` | boolean | `false` | Show `< >` markers around the label. Does not expand the section. |

An accordion must be in the content slot and cannot be in a `row`.

```lua
Add('accordion', { key = 'fine-tune', label = 'Fine tune', value = false })
Add('slider', { key = 'depth', section = 'fine-tune', label = 'Depth', value = 0, min = -1, max = 1, step = 0.05 }, function(event)
    print('Depth:', event.value)
end)
```

## Callbacks

Element callbacks receive one table:

```lua
{
    menuId = '...',
    pageId = '...',
    elementId = '...',
    action = 'change',  -- 'change', 'activate', 'previous', 'next' or 'child'
    value = true,       -- type depends on the element
    meta = nil,         -- { child = { ... } } for imageboxcontainer only
}
```

Before calling you, Menu v2 checks that the menu and page are active, the element is not disabled or busy, the action is allowed for that element, and the value is valid for it. Return values from callbacks are ignored.

**`persist`**. With the default `persist = true`, a valid `change` value is stored in the menu state before your callback runs, and an error in your callback does not roll it back. For values owned by a service (for example a setting your server must approve), set `persist = false` and write the accepted value back yourself, including after a rejection:

```lua
local settingId
settingId = Add('toggle', { key = 'pvp', label = 'Allow PvP', value = false, persist = false }, function(event)
    local accepted = MyService.TrySetPvp(event.value) -- your own logic; returns the value that now applies
    Require(Menu:SetElementValue(menuId, pageId, settingId, accepted))
end)
```

`persist` does not save anything to a database.

Callbacks can be plain Lua functions or Cfx function references. Errors are caught and logged in the F8 console, and the UI receives `callback_failed`. Keep callbacks short and validate gameplay actions on your server.

## Navigation: tabs and steppers

### ConfigureNavigation

```lua
exports['feather-menu-v2']:ConfigureNavigation(menuId, spec, callback)
```

Adds a tab bar or a step indicator across the menu's pages, replacing any earlier navigation and callback. Returns `{ revision }`. Create the pages first.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `type` | string | required | `'tabs'` or `'stepper'`. |
| `pages` | table | required | Array of 1 to 64 entries, each referencing a different existing page. |
| `controlled` | boolean | `false` | Tabs only. When `true`, tabs do not switch on their own; your callback calls `NavigateToPage`. Steppers are always controlled. |
| `allowDirectStep` | boolean | `true` | Stepper only. Allow clicking a step heading. Set `false` for strictly sequential flows. |
| `backLabel` | string | `'Back'` | Stepper back button, up to 128 bytes. |
| `nextLabel` | string | `'Next'` | Stepper next button, up to 128 bytes. |
| `finishLabel` | string | `'Finish'` | Last-step button, up to 128 bytes. |

Each `pages` entry:

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `pageId` | string | required | A page ID from `CreatePage`. |
| `label` | string | none | Tab or step label, up to 128 bytes. |
| `disabled` | boolean | `false` | Cannot be selected from the UI. |
| `hidden` | boolean | `false` | Left out of the navigation bar. |
| `complete` | boolean | `false` | Visual "complete" state only. |
| `invalid` | boolean | `false` | Visual "invalid" state only. |

Your resource can still call `NavigateToPage` for disabled or hidden pages. Entries before the active page are also drawn as complete.

The navigation callback receives `{ menuId, mode, fromPageId, toPageId, action, index }`. `action` is `select` for tabs, and `step`, `back`, `next` or `finish` for steppers. `finish` has no `toPageId`. `index` is zero-based: the clicked entry for `select` and `step`, or the current step for `back`, `next` and `finish`. It counts visible entries only, so hidden pages shift it. Prefer `toPageId` in your logic.

**Tabs**

```lua
local appearanceId = Require(Menu:CreatePage(menuId, { key = 'appearance' })).pageId
Require(Menu:ConfigureNavigation(menuId, {
    type = 'tabs',
    pages = {
        { pageId = mainPageId, label = 'General' },
        { pageId = appearanceId, label = 'Appearance' },
    },
}))
```

**Stepper**

A stepper only sends intents. Your callback decides whether to move, and it does not validate or save anything for you.

```lua
local reviewId = Require(Menu:CreatePage(menuId, { key = 'review' })).pageId
Require(Menu:ConfigureNavigation(menuId, {
    type = 'stepper', allowDirectStep = false,
    nextLabel = 'Continue', finishLabel = 'Finish',
    pages = { { pageId = mainPageId, label = 'Details' }, { pageId = reviewId, label = 'Review' } },
}, function(event)
    if event.action == 'finish' then
        -- validate and save through your own resource here
        Require(Menu:CloseMenu(menuId))
    elseif event.toPageId then
        -- return without navigating to reject the step
        Require(Menu:NavigateToPage(menuId, event.toPageId))
    end
end))
```

### UpdateNavigation

```lua
exports['feather-menu-v2']:UpdateNavigation(menuId, changes)
```

Changes navigation labels or rules and keeps the callback. Returns `{ revision }`. If you include `pages`, send the whole replacement array. Fails with `invalid_state` if navigation was never configured.

```lua
Require(Menu:UpdateNavigation(menuId, {
    pages = {
        { pageId = mainPageId, label = 'Details', complete = true },
        { pageId = reviewId, label = 'Review' },
    },
}))
```

## Lifecycle

### RegisterMenuLifecycle

```lua
exports['feather-menu-v2']:RegisterMenuLifecycle(menuId, callback)
```

Registers one lifecycle callback per menu. Pass `nil` to remove it. Returns `{ registered }`.

The callback receives `{ event, menuId, pageId, fromPageId, reason, replacedByMenuId }` (fields absent when not relevant):

| `event` | When |
| --- | --- |
| `opened` | The menu opened. |
| `closed` | The menu closed. `reason` is `'api'` (your code), `'user'` (Close, Escape or Back) or `'replaced'` (another v2 menu opened; see `replacedByMenuId`). |
| `pageChanged` | The active page changed. Includes `fromPageId`. |
| `suspended` | The game pause menu opened. `reason` is `'pauseMenu'`. The menu is hidden and focus released. |
| `resumed` | The pause menu closed and the menu was restored. `reason` is `'pauseMenu'`. |

A suspended menu resumes only if no other v2 menu took focus meanwhile. Closing or destroying it while suspended stops it from reopening. Stopping your resource or the provider is cleanup and does not guarantee a final callback.

```lua
Require(Menu:RegisterMenuLifecycle(menuId, function(event)
    if event.event == 'closed' then
        print('Menu closed, reason:', event.reason)
    end
end))
```

## Keyboard, controller and key actions

| Input | Behavior |
| --- | --- |
| Tab / Shift+Tab | Move between enabled controls. |
| Up / Down | Move between ordinary buttons. Fields and selectors keep their own editing keys. |
| Enter / Space | Activate the focused button. |
| Escape | Close an open dropdown first, otherwise request menu close. |
| Dropdown arrows, Home, End | Move through options, skipping disabled ones. Enter/Space selects. |
| Grid arrow keys | Move x/y by the configured step. |
| Controller A (south) | Activate or select. |
| Controller B (east) | Back / Escape. |
| Controller shoulders | Previous/next control, useful for leaving a slider or grid. |
| D-pad / left stick | Directional editing or navigation. |

Controllers work when the browser exposes a `standard` gamepad mapping; other mappings are ignored. Text entry still needs a keyboard. Set `controller = false` on a menu to turn gamepad input off for it.

While a v2 menu holds focus, gameplay controls are disabled every frame so movement and other actions do not fire behind the menu.

::: warning Alpha
Controller support is implemented against the browser Gamepad API. Live RedM controller verification is still an open release gate for this alpha.
:::

### RegisterKeyAction and RemoveKeyAction

```lua
exports['feather-menu-v2']:RegisterKeyAction(menuId, key, callback)
exports['feather-menu-v2']:RemoveKeyAction(menuId, key)
```

Registers a shortcut while the menu is open. Both return `{ key }`.

| Parameter | Type | Description |
| --- | --- | --- |
| `menuId` | string | Menu ID. |
| `key` | string | A browser `KeyboardEvent.key` name such as `'F2'`, `'Delete'` or `'r'`, 1 to 32 characters. |
| `callback` | function | Receives `{ menuId, key }`. |

Escape, Tab and keys a focused control uses take precedence. Shortcuts do not fire while typing in an input or textarea.

```lua
Require(Menu:RegisterKeyAction(menuId, 'F2', function(event)
    print('F2 pressed in', event.menuId)
end))
Require(Menu:RemoveKeyAction(menuId, 'F2'))
```

## Limits

| Limit | Value |
| --- | ---: |
| Menus (all resources combined) | 64 |
| Pages per menu | 64 |
| Elements per page | 512 |
| Operations per `ApplyPatch` | 256 |
| Options per choice element | 500 |
| Children per `imageboxcontainer` | 100 |
| Encoded definition or callback payload | 64 KiB |
| Encoded patch | 256 KiB |
| Menu snapshot | 1 MiB |

These are ceilings, not recommended sizes. Exceeding one returns `limit_exceeded`.

## Error codes

| Code | Meaning |
| --- | --- |
| `invalid_input` | A field is misspelled, has the wrong type, is out of range, or a choice `value` does not match an option. Read `message` and `details.path`. |
| `unsupported_element` | The element type is not one of the 23 supported types. |
| `not_found` | The menu, page or element does not exist. After a provider restart, all old IDs return this. |
| `forbidden` | Another resource owns the menu. |
| `unauthenticated` | No calling resource could be identified. Call the exports from your own client resource. |
| `conflict` | Duplicate key, repeated element in a patch, or deleting the active page without a valid fallback. |
| `invalid_state` | The menu is not open on the needed page, has no pages, or has no navigation to update. |
| `focus_unavailable` | Another v2 menu is open and you passed `replace = false`. |
| `limit_exceeded` | A limit above was reached. |
| `not_ready` | The UI has not loaded yet. Use `AwaitReady`. |
| `timeout` | `AwaitReady` waited the full timeout. |

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| `not_ready`, `timeout` or a blank menu | Start `feather-menu-v2` before your resource and call `AwaitReady` before the first `OpenMenu`. Check that `ui/index.html` and `ui/assets` exist. If the UI has not loaded 5 seconds after start, the client prints `NUI did not report ready` in F8. |
| No such export, or `initiate` is missing | The script was written for the other menu version. V2 has only named exports; see [Choose a menu version](#choose-a-menu-version). |
| `not_found` after a restart | `feather-menu-v2` restarted and discarded every menu. Clear saved IDs and rebuild (see [Provider restarts](#menus-pages-and-elements)). |
| `invalid_input` | Read `message` and `details.path`. Common causes are a misspelled field, a value out of range, or a choice `value` that does not match an option. |
| `callback_failed` in the UI | Your callback raised an error. F8 shows `callback failed` with the owner, element ID and error. |
| `transport_unavailable` in the UI | The UI could not reach Menu v2's Lua side, usually while the resource is restarting. |
| Values change on screen but are gone after a restart | Menu state lives in memory only. Save values through your own resource. |
| Image does not show | Check the resource name in the `cfx-nui-` URL, that the file exists, that it is listed in your resource's `files`, and that the path has no spaces. |
| Cursor stays after the menu closes | Another NUI resource is holding focus. Menu v2 only releases its own focus. |

## Complete example

A two-tab camp settings menu opened with `/campmenu`. It builds the menu once, reuses it on later commands, and rebuilds after a provider restart.

```lua
local Menu = exports['feather-menu-v2']

local menuId, generalId, lookId, nameId
local opening = false
local settings = { name = '', town = 'valentine', fire = 2, color = 'red', flag = true }

local function Require(result)
    if not result.ok then
        error(('%s: %s'):format(result.code, result.message), 0)
    end
    return result.value
end

local function BuildMenu()
    menuId = Require(Menu:CreateMenu({
        key = 'camp-settings',
        position = { x = '3%', y = '10%', anchor = 'top-left' },
        persistPosition = false,
        size = { width = '30rem', maxHeight = '80vh' },
        theme = { preset = 'redemption', accent = '#a73732', fontFamily = 'rdr' },
    })).menuId

    generalId = Require(Menu:CreatePage(menuId, { key = 'general' })).pageId
    lookId = Require(Menu:CreatePage(menuId, { key = 'look' })).pageId

    local function Add(pageId, elementType, spec, callback)
        return Require(Menu:AddElement(menuId, pageId, elementType, spec, callback)).elementId
    end

    -- General tab
    Add(generalId, 'header', { key = 'title', value = 'Camp Settings', slot = 'header' })

    nameId = Add(generalId, 'input', {
        key = 'name', label = 'Camp name', value = settings.name, placeholder = 'Riverside', maxLength = 40,
    }, function(event)
        settings.name = event.value
        local problem = #event.value < 3 and 'Use at least 3 characters.' or ''
        Require(Menu:UpdateElement(menuId, generalId, nameId, { error = problem }))
    end)

    Add(generalId, 'dropdown', {
        key = 'town', label = 'Nearest town', value = settings.town,
        options = {
            { value = 'valentine', label = 'Valentine' },
            { value = 'rhodes', label = 'Rhodes' },
            { value = 'blackwater', label = 'Blackwater', disabled = true },
        },
    }, function(event)
        settings.town = event.value
    end)

    Add(generalId, 'slider', {
        key = 'fire', label = 'Campfire size', value = settings.fire, min = 1, max = 5, step = 1,
    }, function(event)
        settings.fire = event.value
    end)

    -- Look tab
    Add(lookId, 'header', { key = 'title', value = 'Camp Look', slot = 'header' })

    Add(lookId, 'colorpicker', {
        key = 'color', label = 'Tent color', value = settings.color,
        options = {
            { value = 'red', label = 'Red', color = '#a73732' },
            { value = 'blue', label = 'Blue', color = '#315b85' },
            { value = 'green', label = 'Green', color = '#3f6b3a' },
        },
    }, function(event)
        settings.color = event.value
    end)

    Add(lookId, 'toggle', { key = 'flag', label = 'Show flag', value = settings.flag }, function(event)
        settings.flag = event.value
    end)

    -- Footer buttons on the General tab
    Add(generalId, 'button', { key = 'save', label = 'Save', slot = 'footer', row = 'actions' }, function()
        TriggerServerEvent('my-camp:save', settings) -- validate on the server
        Require(Menu:CloseMenu(menuId))
    end)
    Add(generalId, 'button', { key = 'close', label = 'Close', slot = 'footer', row = 'actions' }, function()
        Require(Menu:CloseMenu(menuId))
    end)

    Require(Menu:ConfigureNavigation(menuId, {
        type = 'tabs',
        pages = {
            { pageId = generalId, label = 'General' },
            { pageId = lookId, label = 'Look' },
        },
    }))

    -- Delete clears the camp name
    Require(Menu:RegisterKeyAction(menuId, 'Delete', function()
        settings.name = ''
        Require(Menu:SetElementValue(menuId, generalId, nameId, ''))
    end))

    Require(Menu:RegisterMenuLifecycle(menuId, function(event)
        if event.event == 'closed' then
            print('[my-camp] menu closed:', event.reason)
        end
    end))
end

RegisterCommand('campmenu', function()
    if opening then return end
    opening = true
    CreateThread(function()
        local success, problem = pcall(function()
            Require(Menu:AwaitReady(5000))
            if not menuId then BuildMenu() end
            Require(Menu:OpenMenu(menuId, { pageId = generalId }))
        end)
        if not success then
            print('[my-camp] ' .. tostring(problem))
            if menuId then Menu:DestroyMenu(menuId) end
            menuId = nil
        end
        opening = false
    end)
end, false)

-- A provider restart discards every menu. Rebuild on the next command.
AddEventHandler('onClientResourceStop', function(resource)
    if resource == 'feather-menu-v2' then menuId = nil end
end)
```

## Migrating from v1

| v1 (`feather-menu`) | v2 (`feather-menu-v2`) |
| --- | --- |
| `exports['feather-menu']:initiate()` | Call named exports on `exports['feather-menu-v2']` directly. |
| `FeatherMenu:RegisterMenu(id, config, callbacks)` | `CreateMenu({ key = ... })`, plus `RegisterMenuLifecycle` for open/close/page events. |
| `menu:RegisterPage(id)` | `CreatePage(menuId, { key = ... })` |
| `page:RegisterElement(type, data, cb)` | `AddElement(menuId, pageId, type, spec, cb)`. Every element needs a `key`; `start` becomes `value`. |
| `element:update(data)` | `UpdateElement` or `SetElementValue` |
| `element:UnRegister()` | `RemoveElement` |
| `menu:Open({ startupPage = page })` | `OpenMenu(menuId, { pageId = pageId })` |
| `menu:Close()` | `CloseMenu(menuId)` |
| `page:RouteTo()` | `NavigateToPage(menuId, pageId)` |
| `keyclicks` config | `RegisterKeyAction` |
| `style` / raw CSS | `theme` and `size` tokens |
| `html` element | Not supported |
| `FeatherMenu:Notify(...)` | Use `feather-notify` |

## Building from source

Server operators should use the release zip. A source checkout has no built UI: the `ui/` folder is generated and not committed, so build it before running the resource.

You need Node 22 and pnpm 9.15.0. The Vue/Vite project is in `web/` and builds into `ui/`.

```sh
cd web
pnpm install --frozen-lockfile
pnpm check   # lint, unit tests and a production build
pnpm dev     # browser preview at http://localhost:5174
```

The preview at `http://localhost:5174` renders sample menus without RedM; add `?view=stepper` for the stepper sample. It does not run your Lua callbacks.

The Lua tests need Lua 5.4 and run from the repository root:

```sh
lua tests/lua/validation_spec.lua .
lua tests/lua/runtime_spec.lua .
```

To build the same runtime-only zip locally, run `python scripts/package_release.py` from the repository root. It writes `.artifacts/feather-menu-v2.zip` and its `.sha256` file. Check a zip with `python scripts/verify_release.py <path-to-zip>`.

Releases are published automatically on every push to `main`, using the version in `web/package.json`. Versions with a hyphen, such as `2.0.0-alpha.12`, are published as prereleases.

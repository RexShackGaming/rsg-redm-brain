---
title: "Locale"
description: "Register translations and translate text per player with feather-core RegisterLocale, TranslateLocale and SetClientLocale, using account languages."
---

# Locale <Badge type="info" text="Shared" />

`feather-core` keeps a translation registry and each player's preferred language. Core ships no presentation strings itself: every resource registers the strings it shows, and translates them through Core so the player's account language is used.

## How the language is chosen

- A player's language is an **account** setting, so it applies before character selection and does not change when they switch characters. See [Accounts](/api/User#account-settings-routes).
- If the player has no saved language, or it is no longer registered, `Config.DefaultLang` (`'en_us'`) is used.
- `Config.DefaultLang` must match a locale that an installed resource registers. Core does not register one for you.
- Locale codes are exact keys. `en_us` and `en_US` are different locales. Codes saved to account settings are limited to 16 characters.

::: info Two registries
Core's server and client each keep their own registry. Register translations on the side where you call `TranslateLocale`.
:::

## RegisterLocale

<Badge type="info" text="Server" /> <Badge type="info" text="Client" />

```lua
exports['feather-core']:RegisterLocale(locale, translations)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `locale` | string | Locale code, for example `'en_us'`. |
| `translations` | table | Key to format string. Values are passed to `string.format`. |

If the locale already exists, new keys are added and existing keys are left unchanged; the first registration of a key wins. Prefix your keys with your resource name to avoid collisions.

**Returns** `ok = true` with `{ locale }`, or `invalid_input` if `locale` is empty or `translations` is not a table.

```lua
local result = exports['feather-core']:RegisterLocale('en_us', {
    ['myshop.title'] = 'General Store',
    ['myshop.bought'] = 'You bought %d %s for $%.2f.'
})

if not result.ok then
    print(('locale registration failed: %s'):format(result.code))
end
```

## TranslateLocale

<Badge type="info" text="Server" /> <Badge type="info" text="Client" />

```lua
exports['feather-core']:TranslateLocale(source, key, ...)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `source` | number | Server: the player whose language to use. Client: ignored, pass `0`. |
| `key` | string | Translation key. |
| `...` | any | Values for the format string. |

On the server, the player's saved account language is used, or `Config.DefaultLang` if the source has no connected account. On the client, the local player's active language is used. If the client has not loaded it yet, Core fetches it through `core.account.settings.get.v1` (so the first call can yield) and falls back to `Config.DefaultLang`.

**Returns** `ok = true` with the translated string. Fails with `invalid_input` if `key` is empty, or `internal_error` if formatting fails (for example a missing format argument).

```lua
-- Server
local text = exports['feather-core']:TranslateLocale(source, 'myshop.bought', 2, 'apples', 1.5)
if text.ok then
    exports['feather-core']:SendNotification({ source = source, message = text.value })
end
```

```lua
-- Client
local title = exports['feather-core']:TranslateLocale(0, 'myshop.title')
local label = title.ok and title.value or 'General Store'
```

::: warning Missing translations still return ok
A missing key returns `ok = true` with the text `Translation [en_us][myshop.title] does not exist`, and an unregistered locale returns `Locale [xx_xx] does not exist`. If you need a fallback, check for those prefixes yourself.
:::

```lua
local function Text(key, fallback, ...)
    local result = exports['feather-core']:TranslateLocale(0, key, ...)
    local text = result.ok and result.value
    if type(text) ~= 'string' or text:match('^Translation %[') or text:match('^Locale %[') then
        return fallback
    end
    return text
end
```

## SetClientLocale

<Badge type="info" text="Client" />

```lua
exports['feather-core']:SetClientLocale(locale)
```

Changes the language the local client translates with. It does not save anything; to change the player's saved preference, call the `core.account.settings.update.v1` route first.

| Parameter | Type | Description |
| --- | --- | --- |
| `locale` | string | A locale registered on the client. |

**Returns** `ok = true` with `{ locale }`.

| Code | When |
| --- | --- |
| `invalid_input` | The locale is not registered on the client. |
| `invalid_context` | Called on the server. |

When the language actually changes, Core fires the local client event `feather-core:locale:changed` with the new locale. Rebuild any open UI text when you receive it.

```lua
-- Client: save the preference, then apply it
CreateThread(function()
    local updated = exports['feather-core']:CallRPCAsync('core.account.settings.update.v1', { locale = 'en_us' })
    if type(updated) == 'table' and updated.ok then
        exports['feather-core']:SetClientLocale(updated.value.locale)
    end
end)

AddEventHandler('feather-core:locale:changed', function(locale)
    RefreshMenuLabels()
end)
```

The client also loads the saved language on its own after `playerSpawned`, retrying up to 10 times one second apart.

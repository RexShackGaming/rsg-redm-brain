---
title: "HUD"
description: "feather-hud for RedM: the always-on resource strip showing cash, gold, tokens and XP rank. Install order, Config.ResourceStrip anchors and XP levels."
---

# HUD <Badge type="info" text="Server" /> <Badge type="info" text="Client" />

`feather-hud` draws the active character's cash, gold, tokens, XP and derived rank in an always-on resource strip. It is presentation only: it stores no economy data and is not an economy authority. This page covers version `0.3.2`.

## Installation

HUD depends on `feather-core` and `feather-economy`. Start both before it:

```cfg
ensure feather-core
ensure feather-economy
ensure feather-hud
```

After a manifest update, run `refresh` and then restart `feather-hud`.

## Where the values come from

| Value | Source |
| --- | --- |
| Cash, gold | The character's open `dollars` and `gold` wallets in [Economy](/api/Economy), read through the HUD's own RPC route. Balances are integer minor units formatted with each currency's precision. |
| Tokens, XP | The character payload of `Feather:Character:Spawned`. |
| Rank | Calculated by HUD from XP and `Config.XPPerLevel`. Display only. |

The strip refreshes when Economy posts a transaction, and every 10 seconds to catch missed signals. It hides on logout, while the pause menu is open, and when wallets cannot be read, rather than showing zero balances.

## Configuration

All settings are in `config.lua`.

| Setting | Default | Purpose |
| --- | --- | --- |
| `Config.XPPerLevel` | `1900` | XP per displayed level. Level is `floor(xp / XPPerLevel) + 1`. |
| `Config.ResourceStrip.anchor` | `HudPosition.TopRight` | Screen position. Must be a `HudPosition` value. |
| `Config.ResourceStrip.padding` | `26` | Distance in pixels from the left, right or bottom edge. |
| `Config.ResourceStrip.topPadding` | `56` | Distance from the top edge, for `Top*` anchors. Taller so the strip clears RedM's server name text. |
| `Config.ResourceStrip.scale` | `1.2` | Size multiplier. `1.0` is normal size. |
| `Config.ResourceStrip.scrim` | `true` | Dark backdrop behind the text for readability. |

Anchors are `HudPosition.TopLeft`, `TopCenter`, `TopRight`, `MiddleLeft`, `MiddleRight`, `BottomLeft`, `BottomCenter` and `BottomRight`. Use the constant, not a plain string. An unrecognized value logs a warning and falls back to `HudPosition.BottomRight`.

```lua
Config.ResourceStrip = {
    anchor     = HudPosition.BottomRight,
    padding    = 26,
    topPadding = 56,
    scale      = 1.0,
    scrim      = true
}
```

## API

HUD has no public exports. Its `hud.state.get.v1` RPC route and `feather-hud:wallets:invalidate` event are internal. To change what the strip shows, change the underlying Economy wallets or character data.

## Smoke test

Run `HudEconomyContractSmokeTest` in the server console. It expects 2/2 passes (route installed and Economy subscription active) and moves no funds.

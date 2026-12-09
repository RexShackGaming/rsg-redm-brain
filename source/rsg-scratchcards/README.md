# rsg-scratchcards 3.0.1

Old western "match three" scratch cards for the RSG Framework. Requires `rsg-core`, `rsg-inventory` and `oxmysql`. Full details in [DOCS.md](DOCS.md).

## Features
- Usable inventory item with a scratch-off NUI
- Cash prizes, with the result decided on the server
- Unclaimed prizes are paid at next login

## Installation
1. Copy `rsg-scratchcards` into `resources/[framework]`.
2. Add the line in `installation/shared_items.lua` to `rsg-core/shared/items.lua`.
3. Copy `installation/scratchcard.png` to `rsg-inventory/html/images/`.
4. Add `scratchcard` to a shop (price about $1) in your shop resource.
5. `ensure rsg-scratchcards` after `oxmysql`, `rsg-core` and `rsg-inventory`, then restart the server.

The table is created on first start. For a manual install set `Config.AutoDatabase = false` and import `install.sql`.

## How to use
Use the card from your inventory, hold the left mouse button and scratch (or press Reveal all). Three matching symbols wins. Esc closes the card and still pays any win.

## Prizes
| Symbol | Prize | Chance |
|---|---|---|
| Horseshoe | $1 | 15% |
| Wagon wheel | $2 | 8% |
| Whiskey bottle | $5 | 3% |
| Hat | $10 | 1.2% |
| Sheriff star | $25 | 0.4% |
| Gold bars | $100 | 0.08% |

27.68% of cards win. The average payout is $0.76 per card, so sell cards for about $1 to keep it a money sink.

## Configuration
| Option | Default | Description |
|---|---|---|
| `Config.AutoDatabase` | `true` | Create the table on start |
| `Config.AllowPushToTalkWhileOpen` | `true` | Keep push-to-talk working while the card is open |
| `Config.PushToTalkControls` | `{ 0x4BC9DABB }` | Controls left enabled |
| `Config.Item` | `'scratchcard'` | Usable item name |
| `Config.UseCooldown` | `3` | Seconds between cards |
| `Config.PayType` | `'cash'` | Money type for prizes |
| `Config.LogWinsFrom` | `25` | Log prizes of this size or more (0 = never) |
| `Config.TotalWeight` | `10000` | Total used for chances |
| `Config.Prizes` | six prizes | `symbol`, `prize` (whole number), `weight` |

## Developer example
Give a card as a reward (server):
```lua
if exports['rsg-inventory']:CanAddItem(src, 'scratchcard', 1) then
    exports['rsg-inventory']:AddItem(src, 'scratchcard', 1, nil, nil, 'reward')
end
```

## Languages
`en`, `de`, `el`, `es`, `fr`, `ja`, `nl`, `pl`, `pt-br`, `ro`, `ru`, `zh-cn`, `zh-tw`

## Credits
Fonts: Rye and Roboto, loaded from Google Fonts under their own licences.

## License
GPL-3.0-or-later. See [LICENSE](LICENSE).

Support: https://rexshack.tebex.store

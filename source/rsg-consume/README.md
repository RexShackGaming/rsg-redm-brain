<img width="2948" height="497" alt="rsg_framework" src="https://github.com/user-attachments/assets/638791d8-296d-4817-a596-785325c1b83a" />

# 🍞 rsg-consume
**Universal consumption system for RedM using RSG Core.**

![Platform](https://img.shields.io/badge/platform-RedM-darkred)
![License](https://img.shields.io/badge/license-GPL--3.0-green)

> Immersive eating and drinking system for RedM servers built on RSG Core.  
> Adds configurable hunger, thirst, alcohol and stress effects with synchronized animations and props.

---

## 🛠️ Dependencies
- [**rsg-core**](https://github.com/Rexshack-RedM/rsg-core) 🤠 *(notifications, locales)*  
- [**rsg-target**](https://github.com/Rexshack-RedM/rsg-target) 🎯 *(bars, sharing)*  
- [**rsg-inventory**](https://github.com/Rexshack-RedM/rsg-inventory) 🎒 *(item use integration)*  

**Locales:** `en`, `de`, `el`, `es`, `fr`, `ja`, `nl`, `pl`, `pt-br`, `ro`, `ru`, `zh-cn`, `zh-tw`  
**License:** GPL‑3.0  

---

## ✨ Features

### 🍴 Consumable Categories
| Category | Animation | Prop |
|----------|-----------|------|
| `Eat` | hand-held bite | `propname` per item |
| `Drink` | uncork + chug (quick sip when mounted) | `propname` per item |
| `Stew` | bowl + spoon interaction | fixed bowl & spoon |
| `Hotdrinks` | mug hold & sip | fixed coffee mug |
| `Eatcanned` | eat from can | `propname` per item |

- Every item in `shared/config.lua` is registered as **usable** automatically (missing shared items are skipped with a console warning).
- Each item can change **hunger**, **thirst**, **stress** and **alcohol**, and optionally return an item (`giveItem`, e.g. `emptybottle`).

### 🍺 Alcohol System
- Alcoholic drinks raise an alcohol level; food and soft drinks can lower it (negative `alcohol`).
- Above `DrunkThreshold` → drunk walk + screen effect.
- Above `PassOutThreshold` → vomit, pass out, wake up with a hangover.
- Level drops by `DecreaseAmount` every `DecreaseInterval` ms. Drunkness scales with the level (`ScaleDrunkness`), and the level resets on death or character switch.

### 🆕 More features (3.3.0)
- **Fullness limit:** you can't force down food or water when you're already full.
- **Quality and spoiling:** decaying items give less, and rotten food can make you sick.
- **Tolerance and hangovers:** regular drinkers handle more; passing out leaves you thirsty and stressed.
- **Cancel:** press `X` while eating/drinking to stop. Stop early and you get the item back; stop late and you get part of the effect.
- **Buffs and temperature:** coffee gives stamina, stews and tea heal over time, hot food warms you, cold drinks can cool you (needs rsg-hud 3.2.2+).
- **Bars:** order a drink at the counter with cash. Add your bars in `Config.Bars`.
- **Share:** target a nearby player to hand them a drink.
- Other scripts can listen to the server event `rsg-consume:server:consumed`.

### 🔒 Security
- Items are removed **server-side** before the animation plays.
- Return items are only given once per real consumption (one-time server token) — the return event can't be spammed.
- If the client can't play the consume (already busy, passed out, dead) the item is refunded instead of lost.
- Return/refund items check inventory space first; a stuck consume auto-unlocks after 30s.
- Hunger, thirst and stress are applied on the server (stress needs rsg-hud). Skipping the animation (finishing faster than `MinDuration`) gives no effects and refunds the item.
- Eating/drinking is refused while swimming, ragdolled, falling or climbing.
- Props, screen effects and the inventory lock are cleaned up if the resource stops mid-use.

---

## ⚙️ Configuration (`shared/config.lua`)
```lua
Consumables = {
    Drink = {
        ['water'] = {
            hunger = 0,     -- added to hunger (0-100), can be negative
            thirst = 25,    -- added to thirst (0-100), can be negative
            stress = 5,     -- positive relieves stress, negative adds stress
            alcohol = -5,   -- positive gets you drunk, negative sobers you up
            propname = 'p_bottlebeer01a_1',
            giveItem = 'emptybottle', -- optional item returned after drinking
        },
    },
},

AlcoholSystem = {
    DrunkThreshold = 50,
    PassOutThreshold = 200,
    DecreaseAmount = 1,
    DecreaseInterval = 5000,
    MaxAlcoholLevel = 500,
    ScaleDrunkness = true,   -- drunk walk scales between MinDrunkLevel and MaxDrunkLevel
    MinDrunkLevel = 0.3,
    MaxDrunkLevel = 0.95,
},

MinDuration = { Eat = 3000, Drink = 2400, Stew = 1000, Hotdrinks = 3000, Eatcanned = 1600 }, -- server-side anti-skip (ms)
```
`AlcoholEffects` controls the post-fx names and the vomit / sleep / fade / hangover timings.

### 🔌 Integration
Other resources can react to consumption on the client:
```lua
AddEventHandler('rsg-consume:client:onConsume', function(data)
    -- data = the item's config entry (hunger, thirst, stress, alcohol, ...)
end)
```

---

## 🍽️ Item Examples (RSG Inventory)

```lua
bread   = { name = 'bread',   label = 'Bread',              weight = 100, type = 'item', image = 'consumable_bread_roll.png',    unique = false, useable = true, decay = 300, delete = true, shouldClose = true, description = 'A fresh piece of bread' },
water   = { name = 'water',   label = 'Water Bottle',       weight = 100, type = 'item', image = 'consumable_water_bottle.png',  unique = false, useable = true, decay = 300, delete = true, shouldClose = true, description = 'Fresh water to quench your thirst' },
whiskey = { name = 'whiskey', label = 'Whiskey Bottle',     weight = 150, type = 'item', image = 'consumable_whiskey_bottle.png',unique = false, useable = true, decay = 300, delete = true, shouldClose = true, description = 'A strong whiskey that warms you up and goes straight to your head' },
stew    = { name = 'stew',    label = 'Bowl of Stew',       weight = 200, type = 'item', image = 'consumable_stew.png',          unique = false, useable = true, decay = 300, delete = true, shouldClose = true, description = 'A hot, hearty bowl of stew' },
coffee  = { name = 'coffee',  label = 'Cup of Coffee',      weight = 80,  type = 'item', image = 'consumable_coffee.png',        unique = false, useable = true, decay = 300, delete = true, shouldClose = true, description = 'A strong black coffee to wake you up' },
```

---

## 📂 Installation
1. Place `rsg-consume` inside your `resources/[rsg]` folder.  
2. Ensure `rsg-core` and `rsg-inventory` are installed (no ox_lib needed).  
3. Add to your `server.cfg`:
   ```cfg
   ensure rsg-core
   ensure rsg-inventory
   ensure rsg-hud
   ensure rsg-consume
   ```
4. Restart your server.

---

## 📝 Changelog
**3.3.0**
- Added fullness limit, quality scaling, spoilage, alcohol tolerance and hangover, cancel key, timed buffs, warm/cold items, bars, drink sharing and the `rsg-consume:server:consumed` event. See CHANGELOG.md.

**3.2.0**
- Security: skipping the animation no longer gives instant effects (`Config.MinDuration`).
- Fixed: stress was never applied server-side (negative stress items did nothing); alcohol carried over between characters and after death; `SleepDuration` was ignored; pass-out could leave the screen black if you died.
- Changed: drunkness scales with level, effects react immediately, no eating while swimming/ragdolled/falling/climbing (new `cannot_now` locale key).

**3.1.1**
- Fixed: drinking/eating sometimes did not restore thirst/hunger. Values are now applied **server-side** through `exports['rsg-hud']:SetNeed` (works with rsg-hud `Config.ServerNeeds`), instead of a client write that could race the HUD decay loop or be reverted by its gain limiter.

---

## 🌍 Locales
Included: `en`, `de`, `el`, `es`, `fr`, `ja`, `nl`, `pl`, `pt-br`, `ro`, `ru`, `zh-cn`, `zh-tw`  
Loaded automatically by rsg-core. Set the language with `setr rsg:locale de` in `server.cfg`.

---

## 💎 Credits
- **RSG / Rexshack-RedM** — base framework & design  
- Original concept and effects adapted by **Rexshack Dev Team**  
- Alcohol system logic added by **Suu** → [github.com/suu-yoshida](https://github.com/suu-yoshida)  
- Community testers and translators  
- License: GPL‑3.0  

---

## ☕ Support
If you enjoy this script, you can support development here: [buymeacoffee.com/rexshack](https://buymeacoffee.com/rexshack)

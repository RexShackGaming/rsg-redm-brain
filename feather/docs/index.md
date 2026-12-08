---
layout: home
title: Feather Framework
titleTemplate: false
description: Feather is a free, open-source RedM framework in Lua. A contract-based core with characters, inventory, economy, menus and admin, set up by one txAdmin recipe.
markdownStyles: false
---

<HomePage>
<template #feature-rpc>

```lua
-- server.lua
local Core = exports['feather-core']

Core:RegisterContractRPC('bank.balance.v1', function(_, src, ctx)
    -- ctx is built by the server, never sent by the client
    return { ok = true, value = GetBalance(ctx.characterId) }
end, { requireCharacter = true })

-- client.lua
CreateThread(function()
    local Core = exports['feather-core']
    local result = Core:CallRPCAsync('bank.balance.v1', {})
    if result and result.ok then
        print('You have $' .. result.value)
    end
end)
```

</template>
<template #feature-menu>

```lua
local Menu = exports['feather-menu-v2']

local menuId = Menu:CreateMenu({ key = 'store' }).value.menuId
local pageId = Menu:CreatePage(menuId, { key = 'main' })
    .value.pageId

Menu:AddElement(menuId, pageId, 'slider', {
    key = 'qty', label = 'Quantity', value = 1, min = 1, max = 20
}, function(event)
    qty = event.value
end)

Menu:AddElement(menuId, pageId, 'button', {
    key = 'buy', label = 'Buy', slot = 'footer'
}, function()
    local Core = exports['feather-core']
    local result = Core:CallRPCAsync('store.buy.v1', { qty = qty })
    print(result and result.ok and 'Bought!' or 'Purchase failed')
end)

Menu:OpenMenu(menuId)
```

</template>
<template #feature-world>

```lua
local Toolkit = exports['feather-toolkit']
local group = GetRandomIntInRange(0, 0xffffff)

local rest = Toolkit:CreatePrompt({
    control = 0x4CC0E2FE, label = 'Rest',
    groupId = group, mode = 'hold'
}).value.id

CreateThread(function()
    while true do
        Wait(0)
        Toolkit:ShowPromptGroup(group, 'Campfire')
        if Toolkit:IsPromptCompleted(rest).value.completed then
            TriggerServerEvent('camp:rest')
        end
    end
end)
```

</template>
</HomePage>

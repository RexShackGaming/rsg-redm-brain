-- Copyright (C) 2026 RexShackGaming
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
local RSGCore = exports['rsg-core']:GetCoreObject()

local cardId = nil

local function applyNuiFocus(enable)
    if enable then
        SetNuiFocus(true, true)
        if Config.AllowPushToTalkWhileOpen then SetNuiFocusKeepInput(true) end
    else
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
end

-- Closing always claims: the result was decided when the card was used.
local function closeCard()
    if not cardId then return end
    TriggerServerEvent('rsg-scratchcards:server:claim', cardId)
    cardId = nil
    applyNuiFocus(false)
    SendNUIMessage({ action = 'close' })
end

RegisterNetEvent('rsg-scratchcards:client:open', function(card)
    closeCard()
    cardId = card.id
    exports['rsg-inventory']:CloseInventory()
    Wait(200) -- let the inventory release focus first
    applyNuiFocus(true)
    SendNUIMessage({
        action = 'open',
        card = card,
        text = {
            title = locale('ui_title'), subtitle = locale('ui_subtitle'), hint = locale('ui_hint'),
            reveal = locale('ui_reveal'), close = locale('ui_close'), prizes = locale('ui_prizes'),
            win = card.win and locale('ui_win', card.win.prize) or '', lose = locale('ui_lose'),
        },
    })

    CreateThread(function()
        local id = card.id
        while cardId == id do
            if IsEntityDead(PlayerPedId()) then closeCard() break end
            if Config.AllowPushToTalkWhileOpen then
                DisableAllControlActions(0)
                DisableAllControlActions(1)
                DisableAllControlActions(2)
                for _, c in ipairs(Config.PushToTalkControls) do
                    EnableControlAction(0, c, true)
                    EnableControlAction(1, c, true)
                    EnableControlAction(2, c, true)
                end
            end
            Wait(0)
        end
    end)
end)

RegisterNUICallback('revealed', function(_, cb)
    if cardId then TriggerServerEvent('rsg-scratchcards:server:claim', cardId) end
    cb('ok')
end)

RegisterNUICallback('close', function(_, cb)
    closeCard()
    cb('ok')
end)

RegisterNetEvent('RSGCore:Client:OnPlayerUnload', function()
    cardId = nil
    applyNuiFocus(false)
    SendNUIMessage({ action = 'close' })
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and cardId then applyNuiFocus(false) end
end)

-- Player intent validation, rate limits and response delivery.
WeaponNativeEquipmentUI=WeaponNativeEquipmentUI or {}
function WeaponNativeEquipmentUI.Install(equipmentContext)
    local copy=equipmentContext.copy
    local denied=equipmentContext.denied
    local identity=equipmentContext.identity
    local same=equipmentContext.same
    local enabled=equipmentContext.enabled
    local proofInactive=equipmentContext.proofInactive
    local attachmentEnabled=equipmentContext.attachmentEnabled
    local uiPending=equipmentContext.uiPending
    local uiRates=equipmentContext.uiRates
    local adapters=equipmentContext.adapters
    local function allowUI(target,kind)
        local now=GetGameTimer()
        local capacity=kind=='options' and 4 or 2
        local rates=uiRates[target]
        if not rates then rates={}; uiRates[target]=rates end
        local bucket=rates[kind]
        if not bucket then bucket={tokens=capacity,updated=now}; rates[kind]=bucket end
        local elapsed=(now-bucket.updated)%4294967296
        bucket.tokens=math.min(capacity,bucket.tokens+elapsed/1000)
        bucket.updated=now
        if bucket.tokens<1 then return false end
        bucket.tokens=bucket.tokens-1
        return true
    end
    local function replyUI(target,result)
        local request=uiPending[target]
        if not request then return end
        uiPending[target]=nil
        TriggerClientEvent('feather-weapons:client:native-equipment-result',target,request.id,request.scope,result)
    end
    RegisterNetEvent('feather-weapons:server:native-equipment-ui',function(id,kind,intent)
        local target=source
        if not enabled() or not proofInactive()
            or type(id)~='string' or #id<1 or #id>128 or type(intent)~='table'
            or not identity(intent.scope) or uiPending[target] then return end
        if kind~='options' and kind~='change' and kind~='attachment-change' and kind~='repair-change' then return end
        if kind=='repair-change' and (Config.NativeAlphaRepairEnabled~=true or intent.action~='repair') then return end
        if kind=='attachment-change' and (not attachmentEnabled()
            or (intent.action~='install' and intent.action~='remove')) then return end
        if intent.attachmentId~=nil and (type(intent.attachmentId)~='string' or #intent.attachmentId<1 or #intent.attachmentId>100) then return end
        if kind=='change' and intent.action~='equip' and intent.action~='unequip' and intent.action~='move' and intent.action~='unequip_primary' then return end
        if type(intent.itemId)~='number' or intent.itemId<1 or intent.itemId%1~=0 or intent.itemId==math.huge then return end
        local slots={weapon=true,weapon_offhand=true,weapon_shoulder=true,weapon_back=true,
            weapon_melee=WeaponNativeKnife and WeaponNativeKnife.Enabled() or nil}
        if WeaponNativeThrowablePolicy and (WeaponNativeThrowablePolicy.Enabled()
            or (WeaponNativeThrowablePolicy.UnitsEnabled and WeaponNativeThrowablePolicy.UnitsEnabled())) then slots.weapon_throwable=true end
        if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.Enabled() then slots.weapon_utility=true end
        if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.Slots().weapon_utility_secondary then slots.weapon_utility_secondary=true end
        if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.Slots().weapon_utility_tertiary then slots.weapon_utility_tertiary=true end
        if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.Slots().weapon_utility_quaternary then slots.weapon_utility_quaternary=true end
        if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.Slots().weapon_utility_quinary then slots.weapon_utility_quinary=true end
        if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.Slots().weapon_utility_senary then slots.weapon_utility_senary=true end
        if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.Slots().weapon_utility_octonary then slots.weapon_utility_octonary=true end
        if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.Slots().weapon_utility_septenary then slots.weapon_utility_septenary=true end
        if WeaponNativeMeleeCatalog and WeaponNativeMeleeCatalog.Enabled() then
            for _,slot in pairs(WeaponNativeMeleeCatalog.Slots()) do slots[slot]=true end
        end
        if kind=='change' and (type(intent.slot)~='string' or not slots[intent.slot]) then return end
        -- Copy only the bounded protocol fields, never recursively copy arbitrary
        -- client scope keys/tables. Limits apply before Core or Inventory may yield.
        local scope={characterId=intent.scope.characterId,sessionId=intent.scope.sessionId,epoch=intent.scope.epoch}
        if not allowUI(target,kind=='options' and 'options' or 'change') then
            TriggerClientEvent('feather-weapons:client:native-equipment-result',target,id,scope,denied('equipment_rate_limited'))
            return
        end
        local request={id=id,scope=scope}; uiPending[target]=request -- reserve before Core/SQL yields
        local safe={action=kind=='options' and 'options' or intent.action,slot=kind=='change' and intent.slot or nil,
            itemId=intent.itemId,scope=copy(scope)}
        -- Native attachments use the same sealed coordinator, never the legacy RPC.
        -- Client supplies intent only; prepare resolves catalog/material/assignment.
        if kind=='attachment-change' then safe.action='attachment-'..intent.action; safe.attachmentId=intent.attachmentId end
        if kind=='repair-change' then safe.action='repair' end
        if kind=='change' then
            -- UI identifies the clicked item even for Unequip. Resolve its actual
            -- assigned slot from fresh server options, not the client's slot hint.
            local called,preview=pcall(adapters.prepare,target,{action='options',itemId=intent.itemId,scope=safe.scope})
            if uiPending[target]~=request then return end
            if not called or not preview or not preview.ok then return replyUI(target,denied('equipment_preview_changed')) end
            local valid=false
            for _,option in ipairs(preview.value.options) do if option.action==safe.action and option.slot==safe.slot then valid=true end end
            if not valid then return replyUI(target,denied('equipment_option_unavailable')) end
            if safe.action=='unequip' or safe.action=='unequip_primary' then safe.selectedItemId=safe.itemId; safe.itemId=nil end
        end
        if uiPending[target]~=request then return end
        local called,result=pcall(kind=='options' and adapters.prepare or equipmentContext.coordinator.Begin,target,safe)
        if uiPending[target]~=request then return end
        if not called then return replyUI(target,denied('equipment_request_uncertain_no_retry')) end
        if type(result)~='table' then return replyUI(target,denied('equipment_request_uncertain_no_retry')) end
        if kind=='options' or not result.ok then return replyUI(target,result) end
        SetTimeout(45000,function()
            if uiPending[target]==request then replyUI(target,denied('equipment_completion_timeout_no_retry')) end
        end)
    end)

    equipmentContext.replyUI=replyUI
    equipmentContext.allowUI=allowUI
end

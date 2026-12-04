-- Validate current ownership and build an immutable transition specification.
WeaponNativeEquipmentPreparation={}
function WeaponNativeEquipmentPreparation.New(equipmentContext)
    local copy=equipmentContext.copy
    local denied=equipmentContext.denied
    local identity=equipmentContext.identity
    local same=equipmentContext.same
    local pickupRequests=equipmentContext.pickupRequests
    local pickupCurrent=equipmentContext.pickupCurrent
    local attachmentEnabled=equipmentContext.attachmentEnabled
    return function(source,intent)
        if equipmentContext.drain and equipmentContext.drain.IsLatched() and intent.action~='shutdown' then return denied('native_global_shutdown_latched') end
        local attachmentChange=intent.action=='attachment-install' or intent.action=='attachment-remove'
        local funding=intent.action=='throwable-funding'
        local pickup=intent.action=='throwable-pickup'
        if intent.action~='dry-run' and intent.action~='shutdown' and intent.action~='equip' and intent.action~='unequip' and intent.action~='move' and intent.action~='unequip_primary' and intent.action~='options' and intent.action~='repair' and intent.action~='maintenance' and not attachmentChange and not funding and not pickup then return denied('invalid_equipment_action') end
        if attachmentChange and not attachmentEnabled() then return denied('native_attachment_transactions_disabled') end
        if intent.action=='repair' and Config.NativeAlphaRepairEnabled~=true then return denied('native_repair_disabled') end
        if intent.action=='maintenance' and Config.NativeAlphaMaintenanceEnabled~=true then return denied('native_maintenance_disabled') end
        if intent.periodic==true and (intent.action~='maintenance' or Config.NativeAlphaPeriodicWearEnabled~=true) then return denied('native_periodic_wear_disabled') end
        local session=CoreAdapter.ResolveSession(source)
        local state=WeaponCharacterAmmoDispatcher.Status(source)
        if not session or not session.ok or not WeaponNativeEnrollment.Allows(Config,session.value.characterId)
            or not state or state.phase~='active' or state.busy or not same(state.identity,
                {characterId=session.value.characterId,sessionId=session.value.sessionId,epoch=state.identity and state.identity.epoch}) then
            return denied('active_scoped_native_owner_required')
        end
        local bound=copy(state.identity)
        if intent.scope and not same(intent.scope,bound) then return denied('equipment_panel_expired_reopen') end
        if pickup then
            if not WeaponNativeThrowablePolicy or not WeaponNativeThrowablePolicy.UnitsEnabled()
                or Config.NativeAlphaLifecycleWearEnabled~=true or not pickupCurrent(source,bound) then return denied('pickup_reservation_required') end
            local registry=WeaponCharacterAmmoPolicy.Build(WeaponDefinitionCatalog)
            if not registry or registry.limits.ammo_tomahawk_regular~=3 then return denied('pickup_registry_required') end
            local read=exports['feather-inventory']:ReadNativeEquipmentTransition(
                {actorSource=source,characterId=bound.characterId,sessionId=bound.sessionId,epoch=bound.epoch},nil,registry.limits)
            if not read or not read.ok or not pickupCurrent(source,bound) then return denied('pickup_wear_snapshot_unavailable') end
            return {ok=true,value={identity=bound,spec={characterId=bound.characterId,action='throwable-pickup',
                pickupContract=pickupRequests[source].native and 2 or 1,pickupBinding=copy(pickupRequests[source].binding),limits=copy(registry.limits),
                expected=copy(read.value.expected),lifecycleSnapshot=copy(read.value.equipment),
                brokenEquipmentContract=read.value.brokenEquipmentContract,brokenPromotionContract=read.value.brokenPromotionContract}}}
        end
        if intent.action=='shutdown' and Config.NativeAlphaLifecycleWearEnabled==true then
            local context={actorSource=source,characterId=bound.characterId,sessionId=bound.sessionId}
            local snapshot=exports['feather-inventory']:ReadNativeEquipmentTransition(context,nil)
            if not snapshot or not snapshot.ok or type(snapshot.value)~='table' then return denied('final_wear_snapshot_unavailable') end
            return {ok=true,value={identity=bound,spec={characterId=bound.characterId,action='shutdown',
                brokenEquipmentContract=snapshot.value.brokenEquipmentContract,
                brokenPromotionContract=snapshot.value.brokenPromotionContract,
                expected=copy(snapshot.value.expected),lifecycleSnapshot=copy(snapshot.value.equipment)}}}
        end
        if intent.action=='dry-run' or intent.action=='shutdown' then
            return {ok=true,value={identity=bound,spec={characterId=bound.characterId,action=intent.action}}}
        end
        if intent.slot=='weapon_throwable' and (intent.action=='equip' or intent.action=='unequip' or funding) then
            if WeaponNativeThrowablePolicy and WeaponNativeThrowablePolicy.UnitsEnabled and WeaponNativeThrowablePolicy.UnitsEnabled() then
                if funding then return denied('physical_throwable_has_no_separate_funding') end
                local checked=WeaponCharacterAmmoService.ValidateLoadout(source)
                if not checked or not checked.ok then return denied('native_loadout_changed') end
                local registry=WeaponCharacterAmmoPolicy.Build(WeaponDefinitionCatalog)
                if not registry or registry.limits.ammo_tomahawk_regular~=3 then return denied('physical_throwable_registry_required') end
                local context={actorSource=source,characterId=bound.characterId,sessionId=bound.sessionId,epoch=bound.epoch}
                local selected=intent.action=='equip' and intent.itemId or intent.selectedItemId
                local read=exports['feather-inventory']:ReadNativeEquipmentTransition(context,selected,registry.limits)
                if not read or not read.ok then return denied('throwable_units_snapshot_unavailable') end
                local spec,why=WeaponNativeThrowableItem.PrepareUnits(read.value,WeaponDefinitionCatalog,bound,intent)
                if not spec then return denied(why) end
                local now=WeaponCharacterAmmoDispatcher.Status(source)
                if not now or now.phase~='active' or now.busy or not same(now.identity,bound)
                    or not WeaponNativeThrowablePolicy.UnitsEnabled()
                    or not CoreAdapter.IsSessionCurrent(source,bound.sessionId,bound.characterId) then return denied('native_owner_changed') end
                return {ok=true,value={identity=bound,spec=spec}}
            end
            if not WeaponNativeThrowablePolicy or not WeaponNativeThrowablePolicy.Enabled() or not WeaponNativeThrowableItem then
                return denied('native_throwable_disabled')
            end
            local checked=WeaponCharacterAmmoService.ValidateLoadout(source)
            if not checked or not checked.ok then return denied('native_loadout_changed') end
            local context={actorSource=source,characterId=bound.characterId,sessionId=bound.sessionId}
            local read=exports['feather-inventory']:ReadNativeEquipmentTransition(context,intent.action=='equip' and intent.itemId or nil)
            if not read or not read.ok then return denied('throwable_equipment_snapshot_unavailable') end
            local preparation=copy(intent)
            if funding then
                if (intent.amount~=1 and intent.amount~=-1) or type(intent.operationId)~='string'
                    or #intent.operationId<1 or #intent.operationId>64 or intent.operationId:find('%c') then return denied('invalid_throwable_funding') end
                preparation.action='unequip'
            end
            local spec,why=WeaponNativeThrowableItem.Prepare(read.value,WeaponDefinitionCatalog,bound,preparation)
            if not spec then return denied(why) end
            if funding then
                local registry=WeaponCharacterAmmoPolicy.Build(WeaponDefinitionCatalog)
                if not registry then return denied('throwable_registry_unavailable') end
                spec.action='throwable-funding'; spec.amount=intent.amount; spec.operationId=intent.operationId
                spec.ammunitionId='ammo_tomahawk_regular'; spec.limits=copy(registry.limits)
            end
            local now=WeaponCharacterAmmoDispatcher.Status(source)
            if not now or now.phase~='active' or now.busy or not same(now.identity,bound)
                or not WeaponNativeThrowablePolicy.Enabled()
                or not CoreAdapter.IsSessionCurrent(source,bound.sessionId,bound.characterId) then return denied('native_owner_changed') end
            return {ok=true,value={identity=bound,spec=spec}}
        end
        if (intent.slot=='weapon_utility' or intent.slot=='weapon_utility_secondary' or intent.slot=='weapon_utility_tertiary'
            or intent.slot=='weapon_utility_quaternary' or intent.slot=='weapon_utility_quinary'
            or intent.slot=='weapon_utility_septenary' or intent.slot=='weapon_utility_octonary' or intent.slot=='weapon_utility_senary') and (intent.action=='equip' or intent.action=='unequip') then
            if GetConvarInt('feather_native_utility',1)~=1 or not WeaponNativeUtilityItem
                or Config.NativeAlphaLifecycleWearEnabled~=true then return denied('native_utility_disabled') end
            local checked=WeaponCharacterAmmoService.ValidateLoadout(source)
            if not checked or not checked.ok then return denied('native_loadout_changed') end
            local context={actorSource=source,characterId=bound.characterId,sessionId=bound.sessionId}
            local read=exports['feather-inventory']:ReadNativeEquipmentTransition(context,intent.action=='equip' and intent.itemId or nil)
            if not read or not read.ok then return denied('utility_equipment_snapshot_unavailable') end
            local proposal={action=intent.action,slot=intent.slot,itemId=intent.itemId,selectedItemId=intent.selectedItemId}
            local logical=intent.slot:sub(8)
            local row=intent.action=='equip' and read.value.candidate
                or read.value.utilityEquipment and read.value.utilityEquipment.equipment[logical]
            local def=type(row)=='table' and type(row.metadata)=='table' and WeaponDefinitionCatalog.weapons[row.metadata.weaponDefinitionId]
            if not def then return denied('utility_definition_required') end
            local spec,why=WeaponNativeUtilityItem.Prepare(read.value,def,bound,proposal)
            if not spec then return denied(why) end
            local now=WeaponCharacterAmmoDispatcher.Status(source)
            if not now or now.phase~='active' or now.busy or not same(now.identity,bound)
                or GetConvarInt('feather_native_utility',1)~=1
                or (spec.lassoFamily and not WeaponNativeUtilityCatalog.ReinforcedEnabled())
                or (spec.davyFamily and not WeaponNativeUtilityCatalog.DavyEnabled())
                or (spec.binocularsFamily and not WeaponNativeUtilityCatalog.BinocularsEnabled())
                or (spec.cameraFamily and not WeaponNativeUtilityCatalog.CameraEnabled())
                or (spec.advancedCameraFamily and not WeaponNativeUtilityCatalog.AdvancedCameraEnabled())
                or (spec.metalDetectorFamily and not WeaponNativeUtilityCatalog.MetalDetectorEnabled())
                or (spec.fishingRodFamily and not WeaponNativeUtilityCatalog.FishingRodEnabled())
                or (spec.improvedBinocularsFamily and not WeaponNativeUtilityCatalog.ImprovedBinocularsEnabled())
                or not CoreAdapter.IsSessionCurrent(source,bound.sessionId,bound.characterId) then return denied('native_owner_changed') end
            return {ok=true,value={identity=bound,spec=spec}}
        end
        local meleeChange=false
        if WeaponNativeMeleeCatalog and GetConvarInt('feather_native_melee',1)==1 then
            for _,slot in pairs(WeaponNativeMeleeCatalog.Slots()) do
                if slot==intent.slot and (intent.action=='equip' or intent.action=='unequip') then meleeChange=true end
            end
        end
        if meleeChange then
            if Config.NativeAlphaLifecycleWearEnabled~=true then return denied('native_melee_disabled') end
            local checked=WeaponCharacterAmmoService.ValidateLoadout(source)
            if not checked or not checked.ok then return denied('native_loadout_changed') end
            local context={actorSource=source,characterId=bound.characterId,sessionId=bound.sessionId}
            local read=exports['feather-inventory']:ReadNativeEquipmentTransition(context,intent.action=='equip' and intent.itemId or nil)
            if not read or not read.ok then return denied('melee_equipment_snapshot_unavailable') end
            local spec,why=WeaponNativeMeleeCatalog.Prepare(read.value,WeaponDefinitionCatalog,bound,intent)
            if not spec then return denied(why) end
            local now=WeaponCharacterAmmoDispatcher.Status(source)
            if not now or now.phase~='active' or now.busy or not same(now.identity,bound)
                or GetConvarInt('feather_native_melee',1)~=1
                or not CoreAdapter.IsSessionCurrent(source,bound.sessionId,bound.characterId) then return denied('native_owner_changed') end
            return {ok=true,value={identity=bound,spec=spec}}
        end
        local knifeChange=intent.slot=='weapon_melee' and (intent.action=='equip' or intent.action=='unequip')
        if knifeChange then
            if GetConvarInt('feather_native_knife',0)~=1 or not WeaponNativeKnife
                or Config.NativeAlphaLifecycleWearEnabled~=true then return denied('native_knife_disabled') end
            local checked=WeaponCharacterAmmoService.ValidateLoadout(source)
            if not checked or not checked.ok then return denied('native_loadout_changed') end
            local context={actorSource=source,characterId=bound.characterId,sessionId=bound.sessionId}
            local read=exports['feather-inventory']:ReadNativeEquipmentTransition(context,intent.action=='equip' and intent.itemId or nil)
            if not read or not read.ok then return denied('knife_equipment_snapshot_unavailable') end
            local spec,why=WeaponNativeKnife.Prepare(read.value,WeaponDefinitionCatalog.weapons.melee_knife,bound,intent)
            if not spec then return denied(why) end
            local now=WeaponCharacterAmmoDispatcher.Status(source)
            if not now or now.phase~='active' or now.busy or not same(now.identity,bound)
                or not CoreAdapter.IsSessionCurrent(source,bound.sessionId,bound.characterId) then return denied('native_owner_changed') end
            return {ok=true,value={identity=bound,spec=spec}}
        end
        local slots={weapon='primary',weapon_offhand='offhand',weapon_shoulder='shoulder',weapon_back='back'}
        local slot=slots[intent.slot]
        local metadataChange=intent.action=='repair' or intent.action=='maintenance' or attachmentChange
        if intent.action~='options' and not metadataChange and (not slot or (intent.action=='unequip' and intent.itemId~=nil)) then return denied('invalid_equipment_slot_or_item') end
        if metadataChange and (type(intent.itemId)~='number' or intent.itemId<1 or intent.itemId%1~=0 or intent.itemId==math.huge) then return denied('invalid_repair_item') end
        local checked=WeaponCharacterAmmoService.ValidateLoadout(source)
        if not checked or not checked.ok then return denied('native_loadout_changed') end
        local context={actorSource=source,characterId=bound.characterId,sessionId=bound.sessionId,epoch=bound.epoch}
        local unitLimits
        if WeaponNativeThrowablePolicy and WeaponNativeThrowablePolicy.UnitsEnabled and WeaponNativeThrowablePolicy.UnitsEnabled() then
            local registry=WeaponCharacterAmmoPolicy.Build(WeaponDefinitionCatalog);unitLimits=registry and registry.limits
        end
        local snapshot=exports['feather-inventory']:ReadNativeEquipmentTransition(context,(intent.action=='equip' or intent.action=='move' or intent.action=='options' or metadataChange) and intent.itemId or nil,unitLimits)
        if not snapshot or not snapshot.ok or type(snapshot.value)~='table' or snapshot.value.characterId~=bound.characterId then
            return denied('equipment_snapshot_unavailable')
        end
        local value=snapshot.value
        if type(value.expected)~='table' or type(value.equipment)~='table' then return denied('equipment_snapshot_invalid') end
        if intent.action=='options' then
            if type(value.candidate)~='table' or value.candidate.id~=intent.itemId then return denied('owned_candidate_required') end
            -- Advisory occupancy comes from this same authoritative snapshot,
            -- including slots that have no permitted action for the selected item.
            local slotOverview={}
            for _,entry in ipairs({
                {'weapon','Primary'},{'weapon_offhand','Offhand'},
                {'weapon_shoulder','Shoulder'},{'weapon_back','Back'},
                {'weapon_melee','Melee'},{'weapon_melee_secondary','Melee 2'},
                {'weapon_melee_tertiary','Melee 3'},{'weapon_melee_quaternary','Melee 4'},
                {'weapon_melee_quinary','Melee 5'},{'weapon_throwable','Throwable'},
                {'weapon_utility','Utility'},{'weapon_utility_secondary','Utility 2'},
            }) do
                local row=value.expected[entry[1]]
                slotOverview[#slotOverview+1]={slot=entry[1],label=entry[2],
                    state=row and (row.itemId==intent.itemId and 'selected' or 'occupied') or 'open',
                    itemId=row and row.itemId or nil}
            end
            if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.BinocularsEnabled() then
                local row=value.expected.weapon_utility_tertiary
                slotOverview[#slotOverview+1]={slot='weapon_utility_tertiary',label='Utility 3',
                    state=row and (row.itemId==intent.itemId and 'selected' or 'occupied') or 'open',itemId=row and row.itemId}
            end
            if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.CameraEnabled() then
                local row=value.expected.weapon_utility_quaternary
                slotOverview[#slotOverview+1]={slot='weapon_utility_quaternary',label='Utility 4',
                    state=row and (row.itemId==intent.itemId and 'selected' or 'occupied') or 'open',itemId=row and row.itemId}
            end
            if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.AdvancedCameraEnabled() then
                local row=value.expected.weapon_utility_quinary
                slotOverview[#slotOverview+1]={slot='weapon_utility_quinary',label='Utility 5',
                    state=row and (row.itemId==intent.itemId and 'selected' or 'occupied') or 'open',itemId=row and row.itemId}
            end
            if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.ImprovedBinocularsEnabled() then
                local row=value.expected.weapon_utility_senary
                slotOverview[#slotOverview+1]={slot='weapon_utility_senary',label='Utility 6',
                    state=row and (row.itemId==intent.itemId and 'selected' or 'occupied') or 'open',itemId=row and row.itemId}
            end
            if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.MetalDetectorEnabled() then
                local row=value.expected.weapon_utility_septenary
                slotOverview[#slotOverview+1]={slot='weapon_utility_septenary',label='Utility 7',
                    state=row and (row.itemId==intent.itemId and 'selected' or 'occupied') or 'open',itemId=row and row.itemId}
            end
            if WeaponNativeUtilityCatalog and WeaponNativeUtilityCatalog.FishingRodEnabled() then
                local row=value.expected.weapon_utility_octonary
                slotOverview[#slotOverview+1]={slot='weapon_utility_octonary',label='Utility 8',
                    state=row and (row.itemId==intent.itemId and 'selected' or 'occupied') or 'open',itemId=row and row.itemId}
            end
            if value.candidate.metadata and value.candidate.metadata.weaponDefinitionId=='throwable_tomahawk' then
                if not WeaponNativeThrowablePolicy or not (WeaponNativeThrowablePolicy.Enabled()
                    or (WeaponNativeThrowablePolicy.UnitsEnabled and WeaponNativeThrowablePolicy.UnitsEnabled())) or not WeaponNativeThrowableItem then
                    return denied('native_throwable_disabled')
                end
                local options={}
                for _,action in ipairs({'equip','unequip'}) do
                    if WeaponNativeThrowableItem.Prepare(value,WeaponDefinitionCatalog,bound,{action=action,
                        slot='weapon_throwable',itemId=action=='equip' and intent.itemId or nil,selectedItemId=intent.itemId}) then
                        options[#options+1]={action=action,slot='weapon_throwable',label=(action=='equip' and 'Equip' or 'Unequip')..' — Throwable'}
                    end
                end
                local now=WeaponCharacterAmmoDispatcher.Status(source)
                if not now or now.phase~='active' or now.busy or not same(now.identity,bound)
                    or not (WeaponNativeThrowablePolicy.Enabled() or (WeaponNativeThrowablePolicy.UnitsEnabled and WeaponNativeThrowablePolicy.UnitsEnabled()))
                    or not CoreAdapter.IsSessionCurrent(source,bound.sessionId,bound.characterId) then return denied('native_owner_changed') end
                return {ok=true,value={identity=bound,options=options,slots=slotOverview,itemId=intent.itemId}}
            end
            if value.candidate.metadata and (value.candidate.metadata.weaponDefinitionId=='utility_lasso'
                or value.candidate.metadata.weaponDefinitionId=='utility_lasso_reinforced'
                or value.candidate.metadata.weaponDefinitionId=='utility_davy_lantern'
                or value.candidate.metadata.weaponDefinitionId=='utility_binoculars'
                or value.candidate.metadata.weaponDefinitionId=='utility_camera'
                or value.candidate.metadata.weaponDefinitionId=='utility_camera_advanced'
                or value.candidate.metadata.weaponDefinitionId=='utility_metal_detector'
                or value.candidate.metadata.weaponDefinitionId=='utility_fishing_rod'
                or value.candidate.metadata.weaponDefinitionId=='utility_binoculars_improved') then
                if not WeaponNativeUtilityCatalog or not WeaponNativeUtilityCatalog.Enabled() or not WeaponNativeUtilityItem then
                    return denied('native_utility_disabled')
                end
                local options={}
                local def=WeaponDefinitionCatalog.weapons[value.candidate.metadata.weaponDefinitionId]
                local utilitySlots={'weapon_utility','weapon_utility_secondary'}
                if WeaponNativeUtilityCatalog.BinocularsEnabled() then utilitySlots[#utilitySlots+1]='weapon_utility_tertiary' end
                if WeaponNativeUtilityCatalog.CameraEnabled() then utilitySlots[#utilitySlots+1]='weapon_utility_quaternary' end
                if WeaponNativeUtilityCatalog.AdvancedCameraEnabled() then utilitySlots[#utilitySlots+1]='weapon_utility_quinary' end
                if WeaponNativeUtilityCatalog.ImprovedBinocularsEnabled() then utilitySlots[#utilitySlots+1]='weapon_utility_senary' end
                if WeaponNativeUtilityCatalog.MetalDetectorEnabled() then utilitySlots[#utilitySlots+1]='weapon_utility_septenary' end
                if WeaponNativeUtilityCatalog.FishingRodEnabled() then utilitySlots[#utilitySlots+1]='weapon_utility_octonary' end
                for _,slot in ipairs(utilitySlots) do
                  for _,action in ipairs({'equip','unequip'}) do
                    local proposal={action=action,slot=slot,itemId=action=='equip' and intent.itemId or nil,selectedItemId=intent.itemId}
                    local prepared=WeaponNativeUtilityItem.Prepare(value,def,bound,proposal)
                    if prepared then
                        local label=({weapon_utility='Utility',weapon_utility_secondary='Utility 2',weapon_utility_tertiary='Utility 3',weapon_utility_quaternary='Utility 4',weapon_utility_quinary='Utility 5',weapon_utility_septenary='Utility 7',weapon_utility_octonary='Utility 8',weapon_utility_senary='Utility 6'})[slot]
                        options[#options+1]={action=action,slot=slot,replacing=prepared.replacing,
                            label=(prepared.replacing and 'Replace equipped Lasso' or action=='equip' and 'Equip' or 'Unequip')..' — '..label}
                    end
                  end
                end
                local now=WeaponCharacterAmmoDispatcher.Status(source)
                if not now or now.phase~='active' or now.busy or not same(now.identity,bound)
                    or not WeaponNativeUtilityCatalog.Enabled()
                    or not CoreAdapter.IsSessionCurrent(source,bound.sessionId,bound.characterId) then return denied('native_owner_changed') end
                return {ok=true,value={identity=bound,options=options,slots=slotOverview,itemId=intent.itemId}}
            end
            local meleeDef=WeaponNativeMeleeCatalog and value.candidate.metadata and WeaponDefinitionCatalog.weapons
                and WeaponDefinitionCatalog.weapons[value.candidate.metadata.weaponDefinitionId]
            if WeaponNativeMeleeCatalog and WeaponNativeMeleeCatalog.Enabled() and WeaponNativeMeleeCatalog.Resolve(meleeDef) then
                local options={}
                -- One compatible action, rather than exposing internal melee slots.
                local assigned
                for _,entry in pairs(value.expected) do if entry.itemId==intent.itemId then assigned=true end end
                local action=assigned and 'unequip' or 'equip'
                for _,slot in ipairs({'weapon_melee','weapon_melee_secondary','weapon_melee_tertiary','weapon_melee_quaternary','weapon_melee_quinary'}) do
                    local proposal={action=action,slot=slot,itemId=action=='equip' and intent.itemId or nil,selectedItemId=intent.itemId}
                    -- Equipping must not silently replace another model.
                    if (action=='unequip' or value.expected[slot]==nil)
                        and WeaponNativeMeleeCatalog.Prepare(value,WeaponDefinitionCatalog,bound,proposal) then
                        options[1]={action=action,slot=slot,label=action=='equip' and 'Equip' or 'Unequip'}
                        break
                    end
                end
                local now=WeaponCharacterAmmoDispatcher.Status(source)
                if not now or now.phase~='active' or now.busy or not same(now.identity,bound)
                    or not WeaponNativeMeleeCatalog.Enabled()
                    or not CoreAdapter.IsSessionCurrent(source,bound.sessionId,bound.characterId) then return denied('native_owner_changed') end
                return {ok=true,value={identity=bound,options=options,slots=slotOverview,itemId=intent.itemId}}
            end
            if value.candidate.metadata and value.candidate.metadata.weaponDefinitionId=='melee_knife' then
                if not WeaponNativeKnife or not WeaponNativeKnife.Enabled() then return denied('native_knife_disabled') end
                local options={}
                for _,action in ipairs({'equip','unequip'}) do
                    local proposal={action=action,slot='weapon_melee',itemId=action=='equip' and intent.itemId or nil,
                        selectedItemId=intent.itemId}
                    local prepared=WeaponNativeKnife.Prepare(value,WeaponDefinitionCatalog.weapons.melee_knife,bound,proposal)
                    if prepared then options[#options+1]={action=action,slot='weapon_melee',label=(action=='equip' and 'Equip' or 'Unequip')..' — Melee'} end
                end
                local now=WeaponCharacterAmmoDispatcher.Status(source)
                if not now or now.phase~='active' or now.busy or not same(now.identity,bound)
                    or not CoreAdapter.IsSessionCurrent(source,bound.sessionId,bound.characterId) then return denied('native_owner_changed') end
                return {ok=true,value={identity=bound,options=options,slots=slotOverview,itemId=intent.itemId}}
            end
            local catalog=copy(WeaponDefinitionCatalog)
            local registry=WeaponCharacterAmmoPolicy.Build(catalog)
            if not registry then return denied('equipment_catalog_unavailable') end
            local options,assigned={},nil
            for equipped,row in pairs(value.expected) do if row.itemId==intent.itemId then assigned=equipped end end
            local labels={weapon='Primary',weapon_offhand='Offhand',weapon_shoulder='Shoulder',weapon_back='Back'}
            for _,dbSlot in ipairs({'weapon','weapon_offhand','weapon_shoulder','weapon_back'}) do
                local action=assigned and assigned==dbSlot and 'unequip' or not assigned and 'equip' or nil
                if action then
                    local proposed=copy(value.equipment)
                    proposed[slots[dbSlot]]=action=='equip' and copy(value.candidate) or nil
                    local plan=WeaponCharacterAmmoMaterialization.Build(proposed,catalog,registry,bound)
                    if plan and WeaponCharacterAmmoMaterialization.Validate(plan,registry,bound)==true then
                        local occupant=value.equipment[slots[dbSlot]]
                        local definition=occupant and occupant.metadata and catalog.weapons
                            and catalog.weapons[occupant.metadata.weaponDefinitionId]
                        options[#options+1]={action=action,slot=dbSlot,
                            replacing=action=='equip' and occupant~=nil or nil,
                            occupantLabel=definition and definition.label or nil,
                            label=(action=='equip' and 'Equip — ' or 'Unequip — ')..labels[dbSlot]}
                    end
                end
            end
            local explanation
            if assigned=='weapon' or assigned=='weapon_offhand' then
                if value.equipment.primary and value.equipment.offhand then
                    local swapped=copy(value.equipment)
                    swapped.primary,swapped.offhand=swapped.offhand,swapped.primary
                    local plan=WeaponCharacterAmmoMaterialization.Build(swapped,catalog,registry,bound)
                    if plan and WeaponCharacterAmmoMaterialization.Validate(plan,registry,bound)==true then
                        options[#options+1]={action='move',slot=assigned=='weapon' and 'weapon_offhand' or 'weapon',label='Swap hands'}
                    end
                    if assigned=='weapon' then
                        local removed=copy(value.equipment); removed.primary=removed.offhand; removed.offhand=nil
                        local removal=WeaponCharacterAmmoMaterialization.Build(removed,catalog,registry,bound)
                        if removal and WeaponCharacterAmmoMaterialization.Validate(removal,registry,bound)==true then
                            options[#options+1]={action='unequip_primary',slot='weapon',label='Primary — Unequip'}
                            explanation='ui_equipment_promote_hint'
                        end
                    end
                else explanation='ui_equipment_primary_needed' end
            end
            -- Attachment buttons are advisory, read-only previews. The change
            -- coordinator independently repeats every check before payment.
            if assigned and attachmentEnabled() then
                local candidate=value.candidate
                local definition=candidate.metadata and WeaponDefinitionCatalog.weapons[candidate.metadata.weaponDefinitionId]
                local attachmentIds={}
                for id in pairs(WeaponDefinitionCatalog.attachments or {}) do attachmentIds[#attachmentIds+1]=id end
                table.sort(attachmentIds)
                for _,attachmentId in ipairs(attachmentIds) do
                local attachment=WeaponDefinitionCatalog.attachments[attachmentId]
                if definition and candidate.itemName==definition.itemName and attachment then
                    for _,action in ipairs({'install','remove'}) do
                        local plan=WeaponCharacterAttachments.Plan(candidate.metadata,definition,attachment,'attachment-'..action)
                        if plan then
                            local authorization=AttachmentService.AuthorizeNativeModification(source,context,action,definition,attachment)
                            if authorization and authorization.ok then
                                local material=exports['feather-inventory']:ReadNativeAttachmentMaterial(context,attachment.itemName)
                                if material and material.ok and (action=='remove' or
                                    (type(material.value.quantity)=='number' and material.value.quantity>=1)) then
                                    options[#options+1]={kind='attachment',action=action,attachmentId=attachment.id,
                                        label=(action=='install' and 'Install' or 'Remove')..' — '..attachment.label}
                                end
                            end
                        end
                    end
                end
                end
            end
            if Config.NativeAlphaRepairEnabled==true then
                local candidate=value.candidate
                local definition=candidate.metadata and WeaponDefinitionCatalog.weapons[candidate.metadata.weaponDefinitionId]
                if definition and candidate.itemName==definition.itemName then
                    local repaired,cost=WeaponCharacterMaintenance.Repair(candidate.metadata,definition)
                    if repaired and type(cost)=='table' then
                        local material=exports['feather-inventory']:ReadNativeRepairMaterial(context,cost.itemDefinitionId)
                        local quantity=material and material.ok and material.value.quantity
                        if type(quantity)=='number' and quantity%1==0 and quantity<math.huge and quantity>=cost.quantity then
                            options[#options+1]={kind='repair',action='repair',label='Clean / repair — '..cost.quantity..' '..cost.itemDefinitionId}
                        end
                    end
                end
            end
            local now=WeaponCharacterAmmoDispatcher.Status(source)
            if not now or now.phase~='active' or now.busy or not same(now.identity,bound)
                or not CoreAdapter.IsSessionCurrent(source,bound.sessionId,bound.characterId) then return denied('native_owner_changed') end
                return {ok=true,value={identity=bound,options=options,slots=slotOverview,itemId=intent.itemId,explanation=explanation}}
        end
        local spec={characterId=bound.characterId,action=intent.action,slot=intent.slot,expected=copy(value.expected)}
        spec.brokenEquipmentContract=value.brokenEquipmentContract
        spec.brokenPromotionContract=value.brokenPromotionContract
        if intent.periodic==true then spec.periodic=true end
        if Config.NativeAlphaLifecycleWearEnabled==true and (intent.action=='equip' or intent.action=='unequip' or intent.action=='move' or intent.action=='unequip_primary' or attachmentChange) then
            spec.lifecycleSnapshot=copy(value.equipment)
        end
        local proposed=copy(value.equipment)
        if metadataChange then
            local candidate=value.candidate
            if type(candidate)~='table' or candidate.id~=intent.itemId then return denied('owned_repair_item_required') end
            local definition=type(candidate.metadata)=='table' and WeaponDefinitionCatalog.weapons[candidate.metadata.weaponDefinitionId]
            if not definition or candidate.itemName~=definition.itemName then return denied('invalid_repair_definition') end
            local repaired,cost
            if attachmentChange then
                local assigned=false
                for _,row in pairs(value.expected) do if row.itemId==candidate.id then assigned=true end end
                if not assigned then
                    return denied('native_attachment_equipped_owned_item_required')
                end
                local attachment=WeaponDefinitionCatalog.attachments and WeaponDefinitionCatalog.attachments[intent.attachmentId or 'carbine_wide_sight']
                if not attachment then return denied('attachment_definition_unavailable') end
                local authorized=AttachmentService.AuthorizeNativeModification(source,context,
                    intent.action=='attachment-install' and 'install' or 'remove',definition,attachment)
                if not authorized or not authorized.ok then return authorized or denied('attachment_authorization_unavailable') end
                local projected,why=WeaponCharacterAttachments.Plan(candidate.metadata,definition,attachment,intent.action)
                if not projected then return denied(why) end
                local material=exports['feather-inventory']:ReadNativeAttachmentMaterial(context,attachment.itemName)
                if not material or not material.ok then return denied('attachment_material_definition_unavailable') end
                if intent.action=='attachment-install' and (type(material.value.quantity)~='number' or material.value.quantity<1) then
                    return denied('attachment_material_required_before_release')
                end
                spec.attachmentId=projected.attachmentId
                spec.attachmentPolicy={definitionId=attachment.id,slot=attachment.slot,itemName=attachment.itemName,
                    weaponDefinitionId=definition.id,weaponItemName=definition.itemName}
                spec.material=copy(projected.material); spec.material.definitionId=material.value.definitionId
                repaired=projected.after
            elseif intent.action=='maintenance' then
                local assigned=false
                for _,row in pairs(value.expected) do if row.itemId==candidate.id then assigned=true end end
                if not assigned or candidate.revision~=intent.itemRevision then return denied('maintenance_owned_revision_changed') end
                repaired,cost=WeaponCharacterMaintenance.Observe(candidate.metadata,definition,intent.report)
                if repaired then
                    local changed=repaired.condition~=candidate.metadata.condition
                    for key,v in pairs(repaired.maintenance) do changed=changed or v~=candidate.metadata.maintenance[key] end
                    if not changed then return denied('native_maintenance_unchanged') end
                end
            else repaired,cost=WeaponCharacterMaintenance.Repair(candidate.metadata,definition) end
            if not repaired then return denied(cost) end
            if intent.action=='repair' then
            if type(cost)~='table' then return denied('invalid_repair_recipe') end
            local material=exports['feather-inventory']:ReadNativeRepairMaterial(context,cost.itemDefinitionId)
            if not material or not material.ok then return denied('repair_material_definition_unavailable') end
            if type(material.value.quantity)~='number' or material.value.quantity%1~=0
                or material.value.quantity==math.huge or material.value.quantity<cost.quantity then
                return denied('repair_material_required_before_release')
            end
            spec.material={definitionId=material.value.definitionId,itemName=cost.itemDefinitionId,quantity=cost.quantity}
            end
            spec.itemId,spec.itemRevision=candidate.id,candidate.revision
            spec.before,spec.after=copy(candidate.metadata),repaired
            for logical,row in pairs(proposed) do
                if row.id==candidate.id then row.metadata=copy(repaired) end
            end
        elseif intent.action=='move' then
            local candidate=value.candidate
            local origin
            for equipped,row in pairs(value.expected) do if row.itemId==intent.itemId then origin=equipped end end
            local sidearms={weapon=true,weapon_offhand=true}
            if not sidearms[origin] or not sidearms[intent.slot] or origin==intent.slot
                or not value.expected[intent.slot] or not candidate or candidate.id~=intent.itemId
                or candidate.revision~=value.expected[origin].revision then return denied('sidearm_swap_changed') end
            spec.fromSlot=origin; spec.itemId=candidate.id; spec.itemRevision=candidate.revision
            proposed[slots[origin]],proposed[slot]=proposed[slot],proposed[slots[origin]]
        elseif intent.action=='unequip_primary' then
            if intent.slot~='weapon' or intent.itemId~=nil or not value.expected.weapon or not value.expected.weapon_offhand
                or intent.selectedItemId~=value.expected.weapon.itemId then return denied('selected_sidearms_changed') end
            proposed.primary=proposed.offhand; proposed.offhand=nil
        elseif intent.action=='equip' then
            local candidate=value.candidate
            if type(candidate)~='table' or candidate.id~=intent.itemId then return denied('owned_candidate_required') end
            for equipped,row in pairs(value.expected) do
                if row.itemId==candidate.id then return denied('item_already_equipped') end
            end
            spec.itemId,spec.itemRevision=candidate.id,candidate.revision
            proposed[slot]=copy(candidate)
        else
            if not value.expected[intent.slot] then return denied('slot_not_equipped') end
            if intent.selectedItemId and value.expected[intent.slot].itemId~=intent.selectedItemId then
                return denied('selected_equipment_changed')
            end
            proposed[slot]=nil
        end
        local catalog=copy(WeaponDefinitionCatalog)
        if intent.action=='maintenance' then
            local detached,why=WeaponCharacterLifecycleWear.BrokenEquipment(proposed,catalog)
            if not detached then return denied(why) end
            if next(detached) and spec.brokenEquipmentContract~=1 then return denied('broken_equipment_inventory_update_required') end
            spec.brokenEquipment=detached
            if detached.weapon_offhand and detached.weapon_offhand.promote and spec.brokenPromotionContract~=1 then return denied('broken_promotion_inventory_update_required') end
            proposed=WeaponCharacterLifecycleWear.ProjectBroken(proposed,detached)
        end
        local registry=WeaponCharacterAmmoPolicy.Build(catalog)
        if not registry then return denied('equipment_catalog_unavailable') end
        local plan,reason=WeaponCharacterAmmoMaterialization.Build(proposed,catalog,registry,bound)
        if not plan then return denied(reason or 'equipment_loadout_invalid') end
        -- Reject unsupported customization before retiring the current copies.
        local valid=WeaponCharacterAmmoMaterialization.Validate(plan,registry,bound)
        if not valid then return denied('equipment_creation_not_supported') end
        local now=WeaponCharacterAmmoDispatcher.Status(source)
        if not now or now.phase~='active' or now.busy or not same(now.identity,bound) then return denied('native_owner_changed') end
        if spec.periodic and Config.NativeAlphaPeriodicWearEnabled~=true then return denied('native_periodic_wear_disabled') end
        return {ok=true,value={identity=bound,spec=spec}}

    end
end

-- One-use wear readbacks and periodic sampler composition.
WeaponNativeEquipmentMaintenance=WeaponNativeEquipmentMaintenance or {}
function WeaponNativeEquipmentMaintenance.Install(equipmentContext)
    local copy=equipmentContext.copy
    local identity=equipmentContext.identity
    local same=equipmentContext.same
    local pending=equipmentContext.pending
    local stopping=equipmentContext.stopping
    local enabled=equipmentContext.enabled
    local proofInactive=equipmentContext.proofInactive
    local uiPending=equipmentContext.uiPending
    local wearPending=equipmentContext.wearPending
    local periodicIntent=equipmentContext.periodicIntent
    local logoutPending=equipmentContext.logoutPending
    local function requestWear(target,itemId,automatic)
        if not enabled() or Config.NativeAlphaMaintenanceEnabled~=true or not proofInactive() then
            return false
        end
        if not target or target<1 or target%1~=0 or target==math.huge
            or not itemId or itemId<1 or itemId%1~=0 or itemId==math.huge then
            return false
        end
        local status=WeaponCharacterAmmoDispatcher.Status(target)
        local transition=equipmentContext.coordinator.Status(target)
        if wearPending[target] or not status or status.phase~='active' or status.busy
            or not identity(status.identity) or not WeaponNativeEnrollment.Allows(Config,status.identity.characterId)
            or (transition and transition.phase~='active') then return false end
        equipmentContext.sequence=equipmentContext.sequence+1
        local request={ticket=('wear:%s:%s:%s'):format(target,GetGameTimer(),equipmentContext.sequence),identity=copy(status.identity),itemId=itemId,periodic=automatic==true}
        wearPending[target]=request
        SetTimeout(10000,function() if wearPending[target]==request then
            wearPending[target]=nil
            if request.periodic then equipmentContext.periodic.Complete(target,request.identity,'readback_timeout')
            else print('[WeaponNativeMaintenanceCheckpoint] REFUSED readback timeout; no write requested') end
        end end)
        TriggerClientEvent('feather-weapons:client:native-maintenance-read',target,request.ticket,request.identity,request.itemId)
        return true
    end
    RegisterCommand('WeaponNativeMaintenanceCheckpoint',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 then return end
        if not args or #args~=2 then return print('[WeaponNativeMaintenanceCheckpoint] usage: current-server-id equipped-item-id') end
        if not requestWear(tonumber(args[1]),tonumber(args[2]),false) then print('[WeaponNativeMaintenanceCheckpoint] REFUSED scoped active idle owner required') end
    end,true)
    RegisterNetEvent('feather-weapons:server:native-maintenance-report',function(ticket,epoch,itemId,revision,report)
        local target=source
        local request=wearPending[target]
        if not request or ticket~=request.ticket then return end
        wearPending[target]=nil -- single-use before any yielding preflight
        if not enabled() or Config.NativeAlphaMaintenanceEnabled~=true or epoch~=request.identity.epoch or itemId~=request.itemId
            or type(revision)~='number' or revision<0 or revision%1~=0 or revision==math.huge or type(report)~='table' then
            return print('[WeaponNativeMaintenanceCheckpoint] REFUSED stale/invalid owned readback')
        end
        local clean={}
        for _,key in ipairs({'degradation','permanentDegradation','damage','dirt','soot'}) do
            local v=report[key]
            if type(v)~='number' or v~=v or v<0 or v>1 then return print('[WeaponNativeMaintenanceCheckpoint] REFUSED invalid wear values') end
            clean[key]=v
        end
        for key in pairs(report) do if clean[key]==nil then return print('[WeaponNativeMaintenanceCheckpoint] REFUSED unexpected wear field') end end
        if request.periodic then
            if Config.NativeAlphaPeriodicWearEnabled~=true then return end
            local state=WeaponCharacterAmmoDispatcher.Status(target)
            if not state or state.phase~='active' or state.busy or not same(state.identity,request.identity) then return end
            local found
            for _,item in ipairs(WeaponCharacterAmmoService.ReadBoundMaintenanceItems(target) or {}) do if item.id==itemId then found=item end end
            if not found or found.revision~=revision then return end
            local after=WeaponCharacterMaintenance.Observe(found.metadata,found.definition,clean)
            if not after then equipmentContext.periodic.Complete(target,request.identity,'report_refused'); return end
            local changed=after.condition~=found.metadata.condition
            for key,value in pairs(after.maintenance) do changed=changed or value~=found.metadata.maintenance[key] end
            if not changed then equipmentContext.periodic.Complete(target,request.identity,'unchanged'); return end -- no SQL/read/rebuild
            periodicIntent[target]=copy(request.identity)
        end
        local called,result=pcall(equipmentContext.coordinator.Begin,target,{action='maintenance',itemId=itemId,itemRevision=revision,report=clean,scope=copy(request.identity),periodic=request.periodic})
        periodicIntent[target]=nil
        if not called then
            if request.periodic then equipmentContext.periodic.Complete(target,request.identity,'preflight_uncertain') end
            return print('[WeaponNativeMaintenanceCheckpoint] REFUSED transition exception; no automatic retry')
        end
        if request.periodic and not result.ok then equipmentContext.periodic.Complete(target,request.identity,'preflight_refused') end
        if not result.ok then
            print('[WeaponNativeMaintenanceCheckpoint] '..(result.error.code=='native_maintenance_unchanged'
                and 'PASS unchanged wear; no release/SQL writes' or 'REFUSED '..tostring(result.error.code)))
        end
    end)
    equipmentContext.periodic=WeaponNativePeriodicWear.New({
        enabled=function() return enabled() and Config.NativeAlphaMaintenanceEnabled==true and Config.NativeAlphaPeriodicWearEnabled==true end,
        interval=function() return Config.NativeAlphaPeriodicWearIntervalMs or 60000 end,now=GetGameTimer,
        status=function(target)
            local status=WeaponCharacterAmmoDispatcher.Status(target)
            return status and status.identity and WeaponNativeEnrollment.Allows(Config,status.identity.characterId) and status or nil
        end,
        busy=function(target)
            local state=equipmentContext.coordinator.Status(target)
            return wearPending[target]~=nil or pending[target]~=nil or stopping[target]~=nil or uiPending[target]~=nil
                or logoutPending[target]~=nil or (state and state.phase~='active') or false
        end,
        items=function(target) return WeaponCharacterAmmoService.ReadBoundMaintenanceItems(target) end,
        request=function(target,itemId) return requestWear(target,itemId,true) end,
    })
    RegisterCommand('WeaponNativePeriodicWearStatus',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 or not enabled() then return end
        local target=tonumber(args and args[1])
        print('[WeaponNativePeriodicWearStatus] '..json.encode({enabled=Config.NativeAlphaPeriodicWearEnabled==true,state=target and equipmentContext.periodic.Status(target)}))
    end,true)
    if type(CreateThread)=='function' and type(GetPlayers)=='function' then
        CreateThread(function()
            while true do
                for _,target in ipairs(GetPlayers()) do
                    local called=pcall(equipmentContext.periodic.Step,tonumber(target))
                    if not called then print('[WeaponNativePeriodicWear] sampler failed; no automatic mutation requested') end
                end
                Wait(1000)
            end
        end)
    end


end

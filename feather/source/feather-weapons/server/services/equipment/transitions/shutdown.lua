-- Aggregate orderly-stop state and console routes.
WeaponNativeShutdownDrain={}
-- Shutdown is required even when optional wear persistence is disabled. An
-- absent retired proof resource is inactive, just like an installed/stopped one.
function WeaponNativeShutdownDrain.RuntimeAvailable(config,proofState)
    return type(config)=='table' and config.NativeAlphaRuntime==true
        and config.CharacterAmmunitionEnabled==true and config.CharacterAmmoTransportEnabled==true
        and (proofState=='stopped' or proofState=='missing')
end
-- One-way admission latch; never stops the resource or retries an uncertain owner.
function WeaponNativeShutdownDrain.New(api)
    local run
    local T={}
    function T.IsLatched() return run~=nil end
    function T.Status() return run and {phase=run.phase,reason=run.reason,total=#run.roster,completed=run.completed} or {phase='idle'} end
    local function fail(reason) run.phase='failed'; run.reason=reason; api.report(T.Status()) end
    local function roster()
        local ok,value=pcall(api.roster)
        if not ok or type(value)~='table' then return nil end
        local seen,characters,clean={},{},{}
        for _,row in ipairs(value) do
            if type(row)~='table' or type(row.source)~='number' or row.source<1 or row.source%1~=0
                or seen[row.source] or type(row.characterId)~='string' or row.characterId=='' or characters[row.characterId]
                or type(row.sessionId)~='string' or row.sessionId==''
                or type(row.epoch)~='string' or row.epoch=='' then return nil end
            seen[row.source]=true
            characters[row.characterId]=true
            clean[#clean+1]={source=row.source,characterId=row.characterId,sessionId=row.sessionId,epoch=row.epoch}
        end
        table.sort(clean,function(a,b) return a.source<b.source end)
        return clean
    end
    local function poll()
        if run.phase~='draining' and run.phase~='ready' then return end
        if run.phase=='draining' and (api.now()-run.started)%4294967296>=90000 then return fail('drain_timeout_no_retry') end
        local current=roster()
        if run.phase=='failed' then return end -- deadline may fire while an adapter yields
        if not current or #current~=#run.roster then return fail('drain_roster_changed') end
        for i,row in ipairs(current) do
            local old=run.roster[i]
            if row.source~=old.source or row.characterId~=old.characterId or row.sessionId~=old.sessionId
                or row.epoch~=old.epoch then return fail('drain_identity_changed') end
        end
        for i=1,run.completed do
            local row=run.roster[i]
            local ok,state=pcall(api.status,row.source)
            if run.phase=='failed' then return end
            if not ok or not state or state.phase~='parked' or state.commitOutcome~='confirmed'
                or state.sessionId~=row.sessionId then return fail('drain_release_authority_changed') end
        end
        if run.phase=='ready' then api.schedule(poll); return end
        local row=run.roster[run.completed+1]
        if not row then run.phase='ready'; api.report(T.Status()); api.schedule(poll); return end
        local ok,state=pcall(api.status,row.source)
        if run.phase=='failed' then return end
        if not ok or not state or state.sessionId~=row.sessionId then return fail('drain_owner_unavailable') end
        if state.phase=='parked' and state.commitOutcome=='confirmed' then
            run.completed=run.completed+1; run.requested=false
        elseif state.phase=='frozen' then return fail('drain_owner_frozen')
        elseif not run.requested then
            run.requested=true -- reserve before any yielding preflight
            local called,result=pcall(api.begin,row.source,row)
            if not called or not result or result.ok~=true then return fail('drain_release_refused_no_retry') end
        end
        api.schedule(poll)
    end
    function T.Begin()
        if run then return false,'drain_already_latched' end
        run={phase='draining',roster={},completed=0,started=api.now()}
        if api.deadline then api.deadline(function()
            if run.phase=='draining' then fail('drain_timeout_no_retry') end
        end) end
        local value=roster()
        if run.phase=='failed' then return false,run.reason end
        if not value then fail('drain_roster_unavailable'); return false,run.reason end
        run.roster=value
        -- Preflight every owner before starting any release.
        for _,row in ipairs(value) do
            local ok,state=pcall(api.status,row.source)
            if run.phase=='failed' then return false,run.reason end
            if not ok or not state or state.sessionId~=row.sessionId
                or (state.phase~='active' and state.phase~='parked') then
                fail('drain_owner_not_idle'); return false,run.reason
            end
        end
        api.schedule(poll)
        return true
    end
    return T
end
WeaponNativeShutdownDrain=WeaponNativeShutdownDrain or {}
function WeaponNativeShutdownDrain.Install(equipmentContext)
    local identity=equipmentContext.identity
    local pending=equipmentContext.pending
    local stopping=equipmentContext.stopping
    local enabled=equipmentContext.enabled
    local uiPending=equipmentContext.uiPending
    local wearPending=equipmentContext.wearPending
    local logoutPending=equipmentContext.logoutPending
    equipmentContext.drain=WeaponNativeShutdownDrain.New({
        now=GetGameTimer,
        deadline=function(fn) SetTimeout(90000,fn) end,
        schedule=function(fn) SetTimeout(500,fn) end,
        roster=function()
            if not WeaponNativeShutdownDrain.RuntimeAvailable(Config,GetResourceState('feather-weapons-native-proof'))
                or not WeaponNativeEnrollment.Validate(Config)
                then return nil end
            local rows={}
            for _,raw in ipairs(GetPlayers()) do
                local target=tonumber(raw)
                local session=CoreAdapter.ResolveSession(target)
                -- An unresolved connected player may be entering a scoped character.
                if not session or not session.ok or type(session.value)~='table' then return nil end
                local state=WeaponCharacterAmmoDispatcher.Status(target)
                if WeaponNativeEnrollment.Allows(Config,session.value.characterId) or state then
                    local bound=stopping[target] or (state and state.identity)
                    if not identity(bound) or bound.characterId~=session.value.characterId
                        or bound.sessionId~=session.value.sessionId then return nil end
                    rows[#rows+1]={source=target,characterId=bound.characterId,sessionId=bound.sessionId,epoch=bound.epoch}
                end
            end
            return rows
        end,
        status=function(target)
            local transition=equipmentContext.coordinator.Status(target)
            if transition and transition.phase~='active' then return transition end
            local state=WeaponCharacterAmmoDispatcher.Status(target)
            if not state or state.phase~='active' or state.busy or pending[target] or wearPending[target]
                or uiPending[target] or logoutPending[target] then return nil end
            return {phase='active',sessionId=state.identity and state.identity.sessionId}
        end,
        begin=function(target,bound) return equipmentContext.coordinator.Begin(target,{action='shutdown',scope=bound}) end,
        report=function(state)
            print('[WeaponNativePrepareStopAll] '..(state.phase=='ready' and 'PASS all scoped connected owners sealed/released; ready to stop resource'
                or 'FAIL '..tostring(state.reason)..'; do not stop or retry; admission remains latched')
                ..' completed='..state.completed..' total='..state.total)
        end,
    })
    RegisterCommand('WeaponNativePrepareStopAll',function(source,args)
        if source~=0 or not enabled() then return end
        if not args or #args~=0 then return print('[WeaponNativePrepareStopAll] REFUSED no arguments expected') end
        local ok,reason=equipmentContext.drain.Begin()
        print('[WeaponNativePrepareStopAll] '..(ok and 'STARTED; admission latched; wait for aggregate PASS before stopping'
            or 'REFUSED '..tostring(reason)))
    end,true)
    RegisterCommand('WeaponNativeShutdownStatus',function(source,args)
        if source~=0 or not enabled() or not args or #args~=0 then return end
        print('[WeaponNativeShutdownStatus] '..json.encode(equipmentContext.drain.Status()))
    end,true)


end

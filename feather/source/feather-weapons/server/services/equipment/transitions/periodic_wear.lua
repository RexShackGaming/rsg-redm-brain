-- Pure periodic sampling scheduler.
WeaponNativePeriodicWear={}
-- Scheduling only. Existing one-use read tickets and sealed transition own I/O.
function WeaponNativePeriodicWear.New(api)
    local states={}
    local T={}
    local function match(a,b)
        return a and b and a.characterId==b.characterId and a.sessionId==b.sessionId and a.epoch==b.epoch
    end
    function T.Step(target)
        if not api.enabled() then states[target]=nil; return nil,'disabled' end
        local interval=api.interval()
        if type(interval)~='number' or interval%1~=0 or interval<15000 or interval>300000 then return nil,'invalid_interval' end
        local status=api.status(target)
        if not status or not status.identity or status.phase~='active' or status.busy or api.busy(target) then return nil,'not_idle' end
        local now=api.now()
        local old=states[target]
        if not old or not match(old.identity,status.identity) then
            local sameSession=old and old.identity.characterId==status.identity.characterId and old.identity.sessionId==status.identity.sessionId
            states[target]={identity={characterId=status.identity.characterId,sessionId=status.identity.sessionId,epoch=status.identity.epoch},
                lastAt=now,cursor=sameSession and old.cursor or 0,unchanged=sameSession and old.unchanged or 0,
                persisted=sameSession and old.persisted or 0,lastOutcome=sameSession and old.lastOutcome or 'waiting'}
            return nil,'waiting'
        end
        if (now-old.lastAt)%4294967296<interval then return nil,'waiting' end
        old.lastAt=now -- reserve before request adapters can yield
        local items=api.items(target)
        if type(items)~='table' or #items==0 or #items>4 then return nil,'no_equipped_copies' end
        local after=api.status(target)
        if states[target]~=old or not after or not match(after.identity,old.identity) or after.phase~='active'
            or after.busy or api.busy(target) then return nil,'context_changed' end
        old.cursor=old.cursor%#items+1
        local item=items[old.cursor]
        local called,accepted=pcall(api.request,target,item.id)
        old.lastOutcome=called and accepted==true and 'read_requested' or 'read_refused'
        return called and accepted==true,old.lastOutcome
    end
    function T.Complete(target,scope,outcome)
        local state=states[target]
        if not state or not match(state.identity,scope) then return false end
        state.lastOutcome=outcome
        if outcome=='unchanged' then state.unchanged=state.unchanged+1 end
        if outcome=='persisted' then state.persisted=state.persisted+1 end
        return true
    end
    function T.Forget(target,sessionId)
        if states[target] and sessionId and states[target].identity.sessionId~=sessionId then return false end
        states[target]=nil; return true
    end
    function T.Status(target)
        local s=states[target]
        return s and {epoch=s.identity.epoch,lastOutcome=s.lastOutcome,unchanged=s.unchanged,persisted=s.persisted,
            intervalMs=api.interval(),cursor=s.cursor} or nil
    end
    return T
end

-- Resource-local pure helpers; no events, exports, state or native calls.
WeaponNativeEquipmentSupport={}
local S=WeaponNativeEquipmentSupport
---@generic T
---@param value T
---@return T
function S.Copy(value)
    if type(value)~='table' then return value end
    local out={};for key,item in pairs(value) do out[key]=S.Copy(item) end;return out
end
function S.Denied(code) return {ok=false,error={code=code}} end
function S.Identity(value)
    if type(value)~='table' then return false end
    for _,key in ipairs({'characterId','sessionId','epoch'}) do
        if type(value[key])~='string' or value[key]=='' or #value[key]>128 then return false end
    end
    return true
end
function S.Same(a,b)
    return S.Identity(a) and S.Identity(b) and a.characterId==b.characterId
        and a.sessionId==b.sessionId and a.epoch==b.epoch
end

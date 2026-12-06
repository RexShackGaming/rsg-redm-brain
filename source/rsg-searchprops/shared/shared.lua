--[[
    Copyright (C) 2026 RexShackGaming
    SPDX-License-Identifier: GPL-3.0-or-later
    Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
]]

SearchProps = SearchProps or {}

-- Unique key for one world prop: model name + position rounded to 0.5 units.
-- The client and the server build the key the same way, so they always agree.
function SearchProps.PropKey(model, x, y, z)
    local function r(v) return math.floor(v * 2 + 0.5) / 2 end
    return ('%s:%.1f:%.1f:%.1f'):format(model, r(x), r(y), r(z))
end

-- Position stored inside a key (nil when the key is malformed).
function SearchProps.KeyPos(key)
    local x, y, z = tostring(key):match('^.+:(%-?%d+%.?%d*):(%-?%d+%.?%d*):(%-?%d+%.?%d*)$')
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if not (x and y and z) then return nil end
    return vector3(x, y, z)
end

-- True when any position in `positions` ([key] = vector3) is within `radius` of x, y, z.
-- Stops a prop being searched again by reporting it at a slightly different position.
function SearchProps.IsNearAny(positions, x, y, z, radius)
    local r2 = radius * radius
    for _, p in pairs(positions) do
        local dx, dy, dz = p.x - x, p.y - y, p.z - z
        if dx * dx + dy * dy + dz * dz <= r2 then return true end
    end
    return false
end

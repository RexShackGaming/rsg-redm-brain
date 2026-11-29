-- Execute the production equipment component order in an isolated fixture.
local file=assert(io.open('fxmanifest.lua','r'));local manifest=file:read('*a');file:close()
local server=assert(manifest:match('server_scripts%s*{(.-)}'))
for path in server:gmatch("'([^']+)'") do
    path=path:gsub('^/','')
    if path:match('^server/services/equipment/transitions/')
        or path=='server/services/equipment/native_equipment_transition.lua' then dofile(path) end
end

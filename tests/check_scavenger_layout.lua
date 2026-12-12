-- Static checks for the client-side Scavenger integration.
local root = arg[0]:match('^(.*)/tests/') or '.'
local function read(path)
    local f = assert(io.open(root .. '/' .. path, 'rb'))
    local txt = f:read('*a')
    f:close()
    return txt
end
local manifest, client, scav = read('fxmanifest.lua'), read('core/client.lua'), read('scavenger/client.lua')
assert(manifest:find("'scavenger/client.lua'", 1, true), 'Scavenger client must be in manifest')
assert(client:find("name ~= 'Scavenger'", 1, true), 'avoid double E handlers')
assert(client:find('hsc_winterfest:scavenger:collected', 1, true), 'NUI pickups must hide props')
assert(scav:find("hsc_winterfest:core:act", 1, true), 'claim must use server validated callback')
assert(scav:find('IsModelInCdimage', 1, true), 'validate prop model before spawn')
assert(not scav:find('SetNuiFocus', 1, true), 'Scavenger should not alter NUI focus')
local server = read('scavenger/server.lua')
assert(server:find('W.Patterns.Collection', 1, true), 'use persistent collection processor')
local all = read('shared/config.lua')
assert(all:find('Config.Activities.Scavenger', 1, true), 'scavenger config required')
print('PASS Scavenger module structure, server claims and NUI isolation')

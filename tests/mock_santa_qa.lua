vec4 = function(x,y,z,w) return {x=x,y=y,z=z,w=w} end
vector4 = vec4
-- Admin-only Santa QA command regression tests; run from resource root:
--   texlua tests/mock_santa_qa.lua
local callbacks, commands, kvp, snapshots, events, sent = {}, {}, {}, {}, {}, {}
local idx = 0
local function copy(value)
    if type(value) ~= 'table' then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = copy(v) end
    return result
end
json = {
    encode = function(value)
        idx = idx + 1
        snapshots[tostring(idx)] = copy(value)
        return tostring(idx)
    end,
    decode = function(value) return copy(snapshots[value]) end,
}
local mt = {
    __sub = function(a, b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}, mt) end,
    __len = function(a) return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z) end,
}
function vec3(x, y, z) return setmetatable({x=x,y=y,z=z}, mt) end
GetResourceKvpString = function(key) return kvp[key] end
SetResourceKvp = function(key, value) kvp[key] = value end
GetPlayerName = function(src) return 'QA Player '..src end
GetPlayerPed = function(src) return src end
local coords = {}
GetEntityCoords = function(src) return coords[src] or vec3(0,0,0) end
local hasAce = false
IsPlayerAceAllowed = function() return hasAce end
TriggerClientEvent = function(name, src, ...)
    sent[#sent+1] = {name=name, src=src, args={...}}
end
AddEventHandler = function(name, handler) events[name] = handler end
RegisterCommand = function(name, handler) commands[name] = handler end
lib = {callback={register=function(name, handler) callbacks[name]=handler end}}
exports = setmetatable({}, {__call=function() end})
dofile('shared/config.lua')
Config.Activities.Santa.Enabled=true
WinterfestBridge = {GetPersistentId=function(src) return 'license:test'..src end}
Config.ActivityActionCooldown = 0
Config.Activities.Santa.MinStepSeconds = 0
dofile('server/answers.lua')
dofile('core/server.lua')
dofile('utils/server.lua')
dofile('santa/server.lua')
local function santa()
    local result = callbacks['hsc_winterfest:core:getActivity'](1,'Santa')
    assert(result and result.ok, 'Could not read Santa progress')
    return result
end
local function command(...)
    return commands.wftest(1, {...})
end
assert(commands.wftest, 'Missing wftest command')
command('santa','finale')
assert(santa().progress.step == 1, 'Testing must be disabled by default')
Config.Testing.Enabled = true
command('santa','finale')
assert(santa().progress.step == 1, 'Non-ACE caller must not change progress')
hasAce = true
command('santa','finale')
local result = santa()
assert(result.progress.step == 8 and not result.progress.completed, 'Finale stage not unlocked')
assert(result.spirit == 0 and result.tickets == 0, 'Skipped clues must not grant rewards')
assert(result.progress.done.airfield and result.progress.done.docks, 'Earlier clues should be marked as tested')
command('santa','tp')
local last
for _, event in ipairs(sent) do
    if event.name == 'hsc_winterfest:qa:teleportToSanta' then last = event end
end
assert(last and last.src == 1 and last.args[1] == 'rescue', 'Teleport must only target current story node')
coords[1] = Config.Activities.Santa.Nodes[8].coords
local action = callbacks['hsc_winterfest:core:act'](1, 'Santa', 'rescue', '')
assert(action and action.ok, 'Final rescue stage must be completable by normal interaction')
assert(santa().progress.completed == true, 'Santa finale should mark chapter complete')
command('santa','reset')
assert(santa().progress.step == 1 and not santa().progress.completed, 'Reset must restart story')
command('santa','step','3')
assert(santa().progress.step == 3 and santa().progress.done.sheriff, 'Manual stage 3 must mark first two nodes tested')
command('santa','step','9')
assert(santa().progress.step == 3, 'Invalid stage must be rejected')
Config.Testing.Enabled = false
command('santa','finale')
assert(santa().progress.step == 3, 'Disabled QA must never mutate progress')
print('PASS admin Santa QA: default-off, ACE gate, no skip rewards, finale, teleport, stage, reset, validation')

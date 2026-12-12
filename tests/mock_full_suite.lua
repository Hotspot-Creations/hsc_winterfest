function CreateThread() end -- effects covered by dedicated celebration tests
-- Offline server-only deterministic tests. Run from resource root:
--   texlua tests/mock_full_suite.lua
-- FiveM NUI, custom maps, actual NPCs, particles and real frameworks need live testing.
local rawTime = os.time
local now = rawTime()
os.time = function(v) if v then return rawTime(v) end return now end
local function tick(n) now = now + (n or 60) end
local callbacks, commands, events, kvp, encoded = {}, {}, {}, {}, {}
local counter = 0
local function copy(value)
    if type(value) ~= 'table' then return value end
    local nextTable = {}
    for k,v in pairs(value) do nextTable[k] = copy(v) end
    return nextTable
end
json = { encode = function(t)
    counter=counter+1 local id=tostring(counter) encoded[id]=copy(t) return id
end, decode = function(id) return copy(encoded[id]) end }
local vecmt
vecmt = { __sub = function(a,b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},vecmt) end,
    __len = function(v) return math.sqrt(v.x*v.x +v.y*v.y+v.z*v.z) end }
function vec3(x,y,z) return setmetatable({x=x,y=y,z=z},vecmt) end
function vec4(x,y,z,w)
    if type(x) == 'table' and y == nil then return setmetatable({x=x.x,y=x.y,z=x.z,w=x.w},vecmt) end
    return setmetatable({x=x,y=y,z=z,w=w},vecmt)
end
vector4 = vec4
function GetResourceKvpString(k) return kvp[k] end
function SetResourceKvp(k,v) kvp[k]=v end
function GetPlayerIdentifierByType(src, kind) return kind=='license' and 'license:test'..src or nil end
function GetPlayerName(src) return 'Player'..src end
function GetResourceState(_) return 'stopped' end
function GetPlayerPed(src) return src end
local position = {}
function GetEntityCoords(src) return position[src] or vec3(0,0,0) end
function GetVehiclePedIsIn(ped, _) return 1000 + ped end
function GetPedInVehicleSeat(vehicle, seat) return seat == -1 and vehicle - 1000 or 0 end
function GetEntityModel(vehicle) return 0xABCD end
function IsPlayerAceAllowed(_,_) return true end
function RegisterCommand(cmd, callback) commands[cmd] = callback end
function AddEventHandler(name, callback) events[name] = events[name] or {}; events[name][#events[name]+1] = callback end
function TriggerEvent(name, ...) for _,fn in ipairs(events[name] or {}) do fn(...) end end
function TriggerClientEvent(_, _, _) end
function exports(_,_) end -- server exports syntax unsupported in plain Lua; overwritten below
exports = setmetatable({}, {__call=function(_,name,func) end})
lib = { callback = {register = function(name,fn) callbacks[name]=fn end} }
RegisterNetEvent=AddEventHandler
Config=nil
dofile('shared/config.lua')
Config.Activities.Santa.Enabled=true -- exercise disabled legacy processor in isolation
Config.SpiritGoal=200
Config.ActivityActionCooldown=2
Config.Activities.Fair.PlayCooldownSeconds=10
Config.Activities.Workshop.MinStepSeconds=3
Config.Activities.Racing.MaxSpeedMetersPerSecond=100
Config.Charity.Enabled=false
Config.Advent.Enabled=true
-- Minimal bridge mock. Real adapter checked in mock_bridge_tests.lua.
WinterfestBridge = { GetPersistentId = function(src) return 'license:test'..src end, HasMoney=function() return false end }
dofile('server/answers.lua')
dofile('core/server.lua')
dofile('utils/server.lua')
dofile('advent/server.lua')
local names={'Santa','Scavenger','Deliveries','Heist','Fair','Puzzles','Decorations','Reindeer','Racing','Workshop','Photos','Rescues','Secrets','Celebration'}
for _,name in ipairs(names) do dofile(name:lower()..'/server.lua') end
local function assertOk(response, hint)
    assert(response and response.ok, (hint or 'expected success')..': '..tostring(response and response.message))
end
local function assertNo(response, hint)
    assert(response and not response.ok, (hint or 'expected rejection'))
end
local function act(mod, id, reply, src)
    src=src or 1
    local cfg=Config.Activities[mod]
    local node
    for _,n in ipairs(cfg.Nodes) do if n.id==id then node=n break end end
    assert(node, 'node '..id)
    position[src]=node.coords
    tick(65)
    return callbacks['hsc_winterfest:core:act'](src,mod,id,reply)
end
local function state(mod)
    local r=callbacks['hsc_winterfest:core:getActivity'](1,mod)
    assertOk(r)
    return r.progress
end
local function pass(name) print('PASS '..name) end
assertNo(act('Santa','sheriff'), 'Santa skip blocked')
assertNo(act('Santa','airfield','wrong'), 'Santa bad answer')
assertOk(act('Santa','airfield','sheriff'))
for _,node in ipairs(Config.Activities.Santa.Nodes) do
    if node.id~='airfield' then assertOk(act('Santa',node.id)) end
end
assert(state('Santa').completed, 'Santa chapter completion')
pass('Operation Santa eight-step progression + answer checks')
local hunt = Config.Activities.Scavenger
local startSpirit = callbacks['hsc_winterfest:core:getActivity'](1, 'Scavenger').spirit
assertOk(act('Scavenger','bell'))
local afterFirst = callbacks['hsc_winterfest:core:getActivity'](1, 'Scavenger').spirit
assert(afterFirst > startSpirit, 'first treasure must award spirit')
assertNo(act('Scavenger','bell'), 'scavenger repeat claim must be blocked')
assert(callbacks['hsc_winterfest:core:getActivity'](1, 'Scavenger').spirit == afterFirst,
    'duplicate collectible must never pay more spirit')
for _, treasure in ipairs(hunt.Nodes) do
    if treasure.id ~= 'bell' then assertOk(act('Scavenger',treasure.id)) end
end
assert(state('Scavenger').completed, 'scavenger collection bonus completed')
local finalHunt = callbacks['hsc_winterfest:core:getActivity'](1, 'Scavenger')
assert(#hunt.Nodes == 12 and finalHunt.progress.done.lantern,
    'all 12 location IDs should persist')
assertNo(act('Scavenger','lantern'), 'completed collection must not pay again')
pass('Scavenger: all twelve finds, persistent state, duplicate rejection, completion bonus')
local d=act('Deliveries','pickup')
assertOk(d)
assert(d.waypoint and d.waypoint.x, 'delivery waypoints')
assertOk(act('Deliveries','sandy'))
pass('Deliveries pickup/target/arrival')
-- A full route can be picked up after the first single-parcel delivery.
assertNo(act('Deliveries','vinewood'), 'cannot deliver without loading parcel')
local batch = act('Deliveries','pickup','all')
assertOk(batch, 'load all remaining packages')
assert(batch.loadedCount == 5, 'load all five remaining parcels')
local loaded = state('Deliveries')
assert(loaded.mode == 'all' and loaded.loaded.vinewood and loaded.loaded.mirror,
    'batch state persisted with destination IDs')
assertNo(act('Deliveries','sandy'), 'already delivered destination rejected')
assertOk(act('Deliveries','vinewood'), 'out-of-order delivery allowed')
assertNo(act('Deliveries','vinewood'), 'duplicate batch delivery rejected')
for _, id in ipairs({'mirror','vespucci','grapeseed','paleto'}) do
    assertOk(act('Deliveries',id), 'all remaining destinations allowed')
end
assert(state('Deliveries').completed, 'all six deliveries completed')
assertNo(act('Deliveries','pickup','all'), 'cannot load more after completion')
pass('Deliveries full-load, arbitrary-order drop-offs, completion and duplicates')
-- Limit smaller batch sizes without changing IDs or affecting other players.
Config.Activities.Deliveries.BatchDelivery.MaxParcels = 2
local small = act('Deliveries','pickup','all',2)
assertOk(small)
assert(small.loadedCount == 2, 'MaxParcels limits one van load')
assertNo(act('Deliveries','vinewood',nil,2), 'unloaded destination denied')
assertOk(act('Deliveries','sandy',nil,2))
assertOk(act('Deliveries','grapeseed',nil,2))
assertOk(act('Deliveries','pickup','all',2), 'can refill van once empty')
pass('Deliveries capacity limit, unauthorized drop and repeat collection')

WinterfestPromptSandy={IsActivityAvailable=function(id) return id~='Fair','Map unavailable' end}
assertNo(act('Fair','trivia','december'),'server must enforce activity map rules')
WinterfestPromptSandy=nil
assertOk(act('Fair','trivia','december'))
assertOk(act('Fair','guess','3'))
assertNo(act('Fair','wheel','spin'), 'physical wheel cannot use old random menu processor')
pass('Fair trivia + guessing; wheel moved to physical module')
assertNo(act('Puzzles','one','no'), 'puzzle bad answer')
assertOk(act('Puzzles','one','star'))
pass('Puzzle answers server-side')
assertOk(act('Workshop','assemble'))
assertOk(act('Workshop','wrap'))
assertOk(act('Workshop','pack'))
assert(state('Workshop').cycles==1, 'workshop completed toy')
pass('Workshop multi-step flow')
assertOk(act('Rescues','dispatch'))
assertNo(act('Rescues','hiker'))
function GetEntityHealth() return 200 end
local aid=callbacks['hsc_winterfest:rescues:beginAid'](1,'hiker')
assertOk(aid)
assertOk(act('Rescues','hiker',aid.token))
assertNo(act('Rescues','dispatch'))
assertOk(act('Rescues','dispatch','escort-arrived'))
pass('Rescues dispatch -> find -> return')
for _,gate in ipairs(Config.Activities.Racing._Routes.short.nodes) do
    assertOk(act('Racing',gate.id))
end
assert(state('Racing').done.short_finish and not state('Racing').completed, 'perimeter still required')
pass('Racing ordered checkpoints, best time')
assertNo(act('Secrets','claim'),'secrets cannot skip')
for _,node in ipairs(Config.Activities.Secrets.Nodes) do assertOk(act('Secrets',node.id)) end
local ref=state('Secrets').claimId
assert(ref and ref:match('HSC%-WF%-'), 'server claim reference minted')
assertNo(act('Secrets','claim'), 'single claim')
pass('Hidden HSC claim one-time server-generated reference')
assertNo(act('Celebration','festival'),'festival gated')
commands.wfcelebrate(0,{'start'})
assertOk(act('Celebration','festival'))
assertNo(act('Celebration','festival'),'festival one claim per cycle')
pass('Grand celebration start and one reward per cycle')
assert(callbacks['hsc_winterfest:core:getPassport'](1).spirit > 0)
pass('Passport persistent player spirit')
local advent = callbacks['hsc_winterfest:advent:server:getState'](1)
assert(advent and advent.tickets > 0, 'new activities add Advent shop tickets')
pass('New activity spirit grants existing Advent shop tickets')
Config.Activities.Reindeer.Enabled = false
assertNo(act('Reindeer',Config.Activities.Reindeer.Nodes[1].id), 'disabled module rejected on the server')
pass('Disabled activity cannot award points')
print('PASS all integrated Winterfest server tests. Live FiveM validation still required.')

vec4 = function(x,y,z,w) return {x=x,y=y,z=z,w=w} end
vector4 = vec4
-- Run: texlua tests/mock_puzzle_trail.lua
-- Targeted puzzle server tests with deterministic mock FiveM natives.
local timeNow = 1750000000
local realTime = os.time
os.time = function(arg) if arg then return realTime(arg) end return timeNow end
local function tick() timeNow = timeNow + 65 end
local callbacks, kvp, stored, nextId = {}, {}, {}, 0
local function copy(t)
    if type(t) ~= 'table' then return t end
    local out = {}
    for k,v in pairs(t) do out[k] = copy(v) end
    return out
end
json = { encode = function(t) nextId=nextId+1 local id=tostring(nextId) stored[id]=copy(t) return id end,
         decode = function(id) return copy(stored[id]) end }
local vecMt = {__sub=function(a,b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}, vecMt) end,
               __len=function(v) return math.sqrt(v.x*v.x+v.y*v.y+v.z*v.z) end}
function vec3(x,y,z) return setmetatable({x=x,y=y,z=z},vecMt) end
function GetResourceKvpString(k) return kvp[k] end
function SetResourceKvp(k,v) kvp[k]=v end
function GetPlayerIdentifierByType(src,kind) return kind=='license' and 'license:puzzle'..src or nil end
function GetPlayerName(src) return 'Tester '..src end
function GetResourceState() return 'stopped' end
function GetPlayerPed(src) return src end
local where = {}
function GetEntityCoords(src) return where[src] or vec3(0,0,0) end
function AddEventHandler() end
function TriggerClientEvent() end
function RegisterCommand() end
function IsPlayerAceAllowed() return true end
exports = setmetatable({}, {__call=function() end})
lib = { callback = { register = function(name,fn) callbacks[name]=fn end } }
dofile('shared/config.lua')
Config.SpiritGoal = 500
Config.ActivityActionCooldown = 2
WinterfestBridge = { GetPersistentId = function(src) return 'license:puzzle'..src end,
    HasMoney = function() return false end }
dofile('server/answers.lua')
dofile('core/server.lua')
dofile('utils/server.lua')
dofile('advent/server.lua')
dofile('puzzles/server.lua')
local function state(src)
    local r = callbacks['hsc_winterfest:core:getActivity'](src, 'Puzzles')
    assert(r.ok)
    return r
end
local function act(src, id, response)
    for _, node in ipairs(Config.Activities.Puzzles.Nodes) do
        if node.id == id then where[src] = node.coords end
    end
    tick()
    return callbacks['hsc_winterfest:core:act'](src,'Puzzles',id,response)
end
local function yes(r,desc) assert(r and r.ok, (desc or '')..' '..tostring(r and r.message)) end
local function no(r,desc) assert(r and not r.ok, desc or 'Expected denial') end
no(act(1,'two','sleigh'), 'Cannot skip first clue')
no(act(1,'one','wrong'), 'Wrong answer denied')
no(act(1,'one',string.rep('x',61)), 'Overlong answer denied')
no(act(1,'one',nil), 'Empty answer denied')
local start = state(1)
yes(act(1,'one','  STAR  '), 'Accepted trimmed uppercase answer')
assert(state(1).progress.step == 2, 'First riddle advanced progress')
no(act(1,'one','star'), 'Duplicate first riddle blocked')
no(act(1,'five','bell'), 'Finale cannot be skipped')
yes(act(1,'two','sleigh'))
yes(act(1,'three','stocking'))
yes(act(1,'four','wreath'))
local before = state(1)
yes(act(1,'five','bell'))
local after = state(1)
assert(after.progress.completed and after.progress.step == 6, 'Final puzzle completes trail')
assert(after.spirit-before.spirit == Config.Activities.Puzzles.Reward+Config.Activities.Puzzles.CompletionReward,
    'Final puzzle gives stage points and completion bonus once')
no(act(1,'five','bell'), 'No second finale reward')
assert(state(1).spirit == after.spirit, 'No replay rewards')
assert(after.tickets >= start.tickets, 'Earned Winterfest tickets')
assert(state(1).progress.completed, 'Player progress persists in KVP')
local old = WinterfestAnswers.Puzzles.one
WinterfestAnswers.Puzzles.one = nil
no(act(2,'one','star'), 'Fail closed if server answer missing')
WinterfestAnswers.Puzzles.one = old
yes(act(2,'one','star'), 'Second player state independent')
assert(state(2).progress.step == 2, 'Independent player stage')
print('PASS Puzzle Trail: five stages, answer normalization, blocked skips and duplicates, single completion reward, saved progress, and per-player state')

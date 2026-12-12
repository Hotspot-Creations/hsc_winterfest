-- Standalone Lua 5.4 mock test: lua tests/mock_server.lua
-- This does not simulate OneSync, Qbox networking, markers, or ox_lib UI.
local root = (... and ... ~= '') and ... or '.'
local calls, commands, events, kvp, objects = {}, {}, {}, {}, {}
local now, currentPos = 10000, {x=0,y=0,z=0}
local idCounter = 0
local function clone(v)
    if type(v) ~= 'table' then return v end
    local copy = {}
    for k,val in pairs(v) do copy[k] = clone(val) end
    return copy
end
local vecMeta
vecMeta = {
    __sub = function(a,b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}, vecMeta) end,
    __len = function(v) return math.sqrt(v.x*v.x+v.y*v.y+v.z*v.z) end,
}
function vec3(x,y,z) return setmetatable({x=x,y=y,z=z}, vecMeta) end
function vec4(x,y,z,w) return {x=x,y=y,z=z,w=w} end
vector3 = vec3
Config = {}
lib = {callback={register=function(name,cb) calls[name]=cb end}}
exports = setmetatable({qbx_core={GetPlayer=function(self,source) return {PlayerData={citizenid='TEST_CID_'..source}} end}}, {__call=function(self,name,fn) self[name]=fn end})
json = {
    encode=function(value) idCounter=idCounter+1; objects[idCounter]=clone(value);return tostring(idCounter) end,
    decode=function(raw) return clone(objects[tonumber(raw)]) end,
}
function GetResourceState(name) return name=='qbx_core' and 'started' or 'missing' end
function GetPlayerName(source) return source==1 and 'Tester' or source==2 and 'OtherTester' or nil end
function GetPlayerPed(source) return source end
function GetEntityCoords(source) return vec3(currentPos.x,currentPos.y,currentPos.z) end
function GetGameTimer() return now end
function IsPlayerAceAllowed(source,ace) return source==1 end
function GetResourceKvpString(key) return kvp[key] end
function SetResourceKvp(key,value) kvp[key] = value end
function GetCurrentResourceName() return 'hsc_winterfest' end
function RegisterCommand(name,cb) commands[name]=cb end
function TriggerClientEvent(event,...) end
function TriggerEvent(name,...) events[#events+1]={name=name,args={...}} end
function AddEventHandler(name,cb) end
function GetNumPlayerIdentifiers(source) return 1 end
function GetPlayerIdentifier(source,index) return 'license:abc123' end
function print(...) end

assert(loadfile(root..'/operation_santa/config.lua'))()
assert(loadfile(root..'/operation_santa/chapters.lua'))()
assert(loadfile(root..'/operation_santa/server_config.lua'))()
assert(loadfile(root..'/operation_santa/server.lua'))()
local get = assert(calls['hsc_winterfest:os:get'])
local advance = assert(calls['hsc_winterfest:os:advance'])
assert(#Config.OperationSanta.Steps == 11)
assert(get(1).step == 0)
assert(advance(1, 'interact', 'c1_01_report').ok == false)
assert(advance(1, 'start').ok == true)
assert(get(1).step == 1)
assert(get(2).step == 0, 'progress must be per citizenid')
assert(advance(1, 'interact', 'c2_01_crate').ok == false, 'cannot skip steps')
assert(advance(1, 'interact', 'c1_01_report').ok == false, 'must validate distance')

for stepIndex, step in ipairs(Config.OperationSanta.Steps) do
    local position = step.Npc and Config.OperationSanta.NPCs[step.Npc].Position
        or Config.OperationSanta.Locations[step.Location]
    currentPos = {x=position.x,y=position.y,z=position.z}
    now=now+1600
    if step.Type=='puzzle' then
        assert(advance(1,'interact',step.Id,'000').ok==false,'invalid code must be rejected')
        now=now+1600
        assert(advance(1,'interact',step.Id,'624').ok==true,'correct code should pass')
    else
        assert(advance(1,'interact',step.Id).ok==true, 'failed objective '..step.Id)
    end
    assert(get(1).step == stepIndex+1, 'step should advance')
end
assert(get(1).finished, 'chapter 2 handoff should finish')
assert(get(1).chapters['1'] ~= nil)
assert(get(1).chapters['2'] ~= nil)
assert(advance(1,'interact','c2_06_return').ok==false,'no replay')
commands.wfosadmin(0, {'reset', '1'})
assert(get(1).step == 0, 'reset should clear progress')
print = io.write
print('Operation Santa server mock: PASS (11 objectives, puzzle, persistence, no skips, admin reset)\n')

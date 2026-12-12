-- Execute actual Operation Santa and onboarding callbacks against two QBX identities.
local callbacks, events, kvp, citizen, now = {}, {}, {}, 'charA', 2000
local position
local mt={}
function vector3(x,y,z) return setmetatable({x=x,y=y,z=z},mt) end
vec3,vec4,vector4=vector3,vector3,vector3
mt.__sub=function(a,b) return vec3(a.x-b.x,a.y-b.y,a.z-b.z) end
mt.__len=function(a) return math.sqrt(a.x^2+a.y^2+a.z^2) end
function GetGameTimer() return now end
function GetPlayerPed() return 1 end
function GetEntityCoords() return position end
function GetPlayerName() return 'Player' end
function GetResourceState(k) return k=='qbx_core' and 'started' or 'missing' end
function GetResourceKvpString(k) return kvp[k] end
function SetResourceKvp(k,v) kvp[k]=v end
GetResourceKvpInt,SetResourceKvpInt=GetResourceKvpString,SetResourceKvp
function RegisterCommand() end
function TriggerEvent() end
function AddEventHandler() end
function RegisterNetEvent(key,fn) events[key]=fn end
local function clone(t)
    if type(t)~='table' then return t end
    local out={}
    for k,v in pairs(t) do out[k]=clone(v) end
    return out
end
json={encode=clone,decode=clone}
lib={callback={register=function(k,fn) callbacks[k]=fn end}}
exports=setmetatable({qbx_core={GetPlayer=function() return {PlayerData={citizenid=citizen}} end}},{__call=function() end})
for _,file in ipairs({'operation_santa/config','operation_santa/chapters','operation_santa/server_config','operation_santa/server','onboarding/config','onboarding/server'}) do
    dofile(file..'.lua')
end
local get=callbacks['hsc_winterfest:os:get']
local act=callbacks['hsc_winterfest:os:advance']
local tour=callbacks['hsc_winterfest:onboarding:status']
local cfg=Config.OperationSanta
source=1
citizen=nil
assert(not tour(1).ready and not get(1).ok)
citizen='charA'
assert(not tour(1).tourSeen)
events['hsc_winterfest:onboarding:seen']('tour')
assert(tour(1).tourSeen)
assert(not act(1,'interact',cfg.Steps[1].Id).ok)
assert(act(1,'start').ok and not act(1,'start').ok)
assert(not act(1,'interact',cfg.Steps[2].Id).ok)
for index,step in ipairs(cfg.Steps) do
    assert(get(1).step==index)
    position=vec3(0,0,0)
    assert(not act(1,'interact',step.Id).ok)
    position=step.Npc and cfg.NPCs[step.Npc].Position or cfg.Locations[step.Location]
    if index==1 then
        step.RequiresMaps={'testUnavailable'}
        assert(get(1).blocked and not act(1,'interact',step.Id).ok)
        step.RequiresMaps=nil
    end
    if step.Type=='puzzle' then
        assert(not act(1,'interact',step.Id,'wrong').ok)
        now=now+2000
    end
    assert(act(1,'interact',step.Id,OperationSantaSecrets.RelayCode).ok)
    assert(not act(1,'interact',step.Id).ok)
    now=now+2000
end
assert(get(1).finished and get(1).chapters['2'])
citizen='charB'
assert(not get(1).started and not tour(1).tourSeen)
citizen='charA'
assert(get(1).finished and tour(1).tourSeen)
print('PASS mission order, distance, map, puzzle, replay and character isolation')

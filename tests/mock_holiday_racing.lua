vec4 = function(x,y,z,w) return {x=x,y=y,z=z,w=w} end
vector4 = vec4
-- Offline tests for Holiday Racing v0.6.30. Run with texlua tests/mock_holiday_racing.lua
local current = 1796530000
local realTime = os.time
os.time = function(t) if t then return realTime(t) end return current end
local data, raw, serial, callbacks, occupied, driver, positions = {}, {}, 0, {}, {}, {}, {}
local function clone(x)
    if type(x) ~= 'table' then return x end
    local t = {}; for k,v in pairs(x) do t[k]=clone(v) end; return t
end
json = {encode=function(t) serial=serial+1;raw[serial]=clone(t);return tostring(serial) end,
        decode=function(key) return clone(raw[tonumber(key)]) end}
local vecmt
vecmt={__sub=function(a,b)return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},vecmt)end,
       __len=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end}
function vec3(x,y,z)return setmetatable({x=x,y=y,z=z},vecmt)end
function GetResourceKvpString(k)return data[k]end
function SetResourceKvp(k,v)data[k]=v end
function GetPlayerPed(src)return src end
function GetEntityCoords(src)return positions[src] or vec3(0,0,0)end
function GetVehiclePedIsIn(src, _)return occupied[src] and 2000+src or 0 end
function GetPedInVehicleSeat(veh,seat)
    local src=veh-2000
    return seat == -1 and driver[src] and src or 0
end
function GetEntityModel(_)return 0xDF00 end
lib={callback={register=function(k,fn)callbacks[k]=fn end}}
exports=setmetatable({},{__call=function()end})
function AddEventHandler()end
Config={}
dofile('shared/config.lua')
WinterfestBridge={GetPersistentId=function(src)return 'license:raceplayer' .. src end}
Config.ActivityActionCooldown=1
Config.SpiritTicketsPer=10
local tickets={}
WinterfestAdvent={GetTickets=function(src)return tickets[src] or 0 end,
    AddTickets=function(src,qty)tickets[src]=(tickets[src] or 0)+qty;return true end}
dofile('core/server.lua')
dofile('utils/server.lua')
dofile('racing/server.lua')
local cfg=Config.Activities.Racing.Routes.short
Config.Activities.Racing.MaxSpeedMetersPerSecond=35 -- exercise minimum travel time on a short gate
local function tick(t)current=current+t end
local function at(id)
    for _,v in ipairs(cfg.Nodes)do if v.id==id then return v end end
    error('missing node '..id)
end
local function act(id,src)
    src=src or 1;positions[src]=at(id).coords
    return callbacks['hsc_winterfest:core:act'](src,'Racing','race_short_'..id,'')
end
local function accept(result)
    assert(result and result.ok, result and result.message or 'no response')
    return result
end
local function reject(result)
    assert(result and not result.ok,'expected rejection')
    return result
end
local function progress()
    local r=callbacks['hsc_winterfest:core:getActivity'](1,'Racing'); assert(r.ok);return r.progress
end
local function status()
    return callbacks['hsc_winterfest:racing:status'](1)
end
local function pass(s)print('PASS '..s)end
reject(act('start'))
occupied[1],driver[1] = true,false
tick(3);reject(act('start'))
driver[1]=true
tick(3);accept(act('start'))
assert(status().running and status().nextIndex==2)
pass('Race start needs an actual driver and activates a persistent run')
tick(1);reject(act('cp3'))
tick(1);reject(act('cp1'))
assert(status().nextIndex == 2, 'wrong-order and impossible-time checkpoints cannot advance')
pass('Out-of-order and impossible travel time rejected')
tick(60);accept(act('cp1'))
assert(status().nextIndex==3)
local response=callbacks['hsc_winterfest:racing:cancel'](1)
accept(response)
assert(not status().running and progress().best==nil)
tick(3);accept(act('start'))
pass('Cancel clears only the active run and allows fresh start')
for _,node in ipairs(cfg.Nodes) do
    if node.id~='start' then tick(100);accept(act(node.id)) end
end
assert(not status().running)
local first=progress()
assert(first.done.short_finish and not first.completed and first.best and status().runsTotal==1)
local pspirit=callbacks['hsc_winterfest:core:getActivity'](1,'Racing').spirit
local ptickets=tickets[1]
assert(pspirit==cfg.CompletionReward and ptickets==math.floor(cfg.CompletionReward/Config.SpiritTicketsPer))
pass('Finish records best, once-daily spirit, ticket conversion')
tick(3);accept(act('start'))
for _,node in ipairs(cfg.Nodes)do
    if node.id~='start' then tick(70);accept(act(node.id)) end
end
assert(progress().best<first.best and status().runsTotal==2)
assert(callbacks['hsc_winterfest:core:getActivity'](1,'Racing').spirit==pspirit)
assert(tickets[1]==ptickets)
pass('Later same-day run improves personal best but cannot duplicate payout')
tick(3);accept(act('start'))
tick(cfg.MaxRaceSeconds+2)
assert(status().expired and not status().running)
accept(act('start'))
assert(status().running)
pass('Expired race may be restarted')
-- Test passenger rejection in the middle of a race.
driver[1]=false
tick(100);reject(act('cp1'))
assert(status().nextIndex==2)
pass('Passenger cannot complete a checkpoint')
print('PASS Holiday Racing v0.6.30 regression suite')

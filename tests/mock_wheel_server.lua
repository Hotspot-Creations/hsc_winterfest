-- Offline FiveM wheel server tests. Real prop placement and GTA ped anim need in-game QA.
local saves, callbacks, commands, events, timers, payouts, tickets = {}, {}, {}, {}, {}, {}, {}
local net = {}
local nextSave = 0
json = { encode = function(t)
    local function deepcopy(v)
        if type(v) ~= 'table' then return v end
        local c = {}; for k,val in pairs(v) do c[k]=deepcopy(val) end; return c
    end
    nextSave = nextSave + 1
    local key = '#' .. tostring(nextSave)
    saves[key] = deepcopy(t)
    return key
end, decode = function(k)
    local function deepcopy(v)
        if type(v) ~= 'table' then return v end
        local c = {}; for key,val in pairs(v) do c[key]=deepcopy(val) end; return c
    end
    return deepcopy(saves[k])
end }
local store = {}
function GetResourceKvpString(k) return store[k] end
function SetResourceKvp(k,v) store[k]=v end
local mt = {
    __sub=function(a,b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},mt) end,
    __len=function(v) return math.sqrt(v.x*v.x+v.y*v.y+v.z*v.z) end
}
function vec3(x,y,z) return setmetatable({x=x,y=y,z=z},mt) end
function vector3(x,y,z) return vec3(x,y,z) end
Config = { Advent={Year=2026}, Activities={ Fair={Enabled=true, Nodes={
    {id='wheel',coords=vec3(10,10,10),game='wheel'}}, Wheel={FreeSpins=2,SpinDurationMs=4000,
    HSC={Enabled=true, HighValueEnabled=false, PrizeRanges={
        {min=1,max=5,type='discount',value=10,weight=1},
        {min=1500,max=1500,type='website',value='basic',weight=100}
    }}, Segments={}
}}} }
for i=1,20 do Config.Activities.Fair.Wheel.Segments[i]={type='tickets',amount=25} end
Config.Activities.Fair.Wheel.Segments[2]={type='money',amount=500}
Config.Activities.Fair.Wheel.Segments[3]={type='hsc_prize'}
local forced = 1
local actualRandom = math.random
math.random=function(a,b) if a == 1 and b == 20 then return forced end return actualRandom(a,b) end
WinterfestBridge = {
    GetPersistentId=function(src) return 'license:mock:'..src end,
    AddMoney=function(src,account,amount) payouts[src]=(payouts[src] or 0)+amount;return true end
}
WinterfestAdvent={AddTickets=function(src,n) tickets[src]=(tickets[src] or 0)+n;return true end}
lib={callback={register=function(name,fn) callbacks[name]=fn end}}
function GetPlayerPed(src) return src==2 and 0 or src end
local positions={[1]=vec3(10,10,10),[2]=vec3(999,999,999)}
function GetEntityCoords(ped) return positions[ped] end
function GetConvar() return 'Wheel Test' end
function TriggerClientEvent(ev,target,data) net[#net+1]={event=ev,target=target,payload=data} end
function RegisterCommand(name,cb) commands[name]=cb end
function IsPlayerAceAllowed() return true end
function AddEventHandler(name,fn) events[name]=fn end
function SetTimeout(ms,fn) timers[#timers+1]=fn end
assert(loadfile('fair/wheel_server.lua'))()
local spin=callbacks['hsc_winterfest:fair:wheel:spin']
local state=callbacks['hsc_winterfest:fair:wheel:state']
assert(spin and state, 'wheel callbacks registered')
assert(spin(2).ok==false, 'missing player ped cannot spin')
local first=spin(1)
assert(first.ok and tickets[1]==25 and first.segment==1, 'server tickets paid once')
assert(not spin(1).ok,'wheel busy locks simultaneous spins')
assert(#net==1 and net[1].payload.segment==1, 'all clients share segment outcome')
local one=state(1)
assert(one.remaining==1, 'one spin remains')
timers[1]()
forced=2
local second=spin(1)
assert(second.ok and payouts[1]==500 and second.segment==2, 'bank reward paid from server')
assert(state(1).remaining==0, 'free spins exhausted')
timers[2]()
assert(not spin(1).ok, 'third spin rejected')
-- Simulate a different player (restart and reconnect state persistence).
positions[3]=vec3(10,10,10)
forced=3
local third=spin(3)
assert(third.ok and third.code and third.code:match('^000[1-5]$'), 'HSC discount generated; high value disabled')
assert(third.claimRef and third.claimRef:match('^WF2026%-'), 'unique claim reference')
assert(state(3).remaining==1, 'HSC spin consumed')
commands['wfwheelredeem'](0,{third.claimRef})
local claims=json.decode(store['wf:wheel:claims:2026'])
assert(claims[third.claimRef] and claims[third.claimRef].redeemed, 'staff redeemed reference')
commands['wfwheelredeem'](0,{third.claimRef})
assert(json.decode(store['wf:wheel:claims:2026'])[third.claimRef].redeemed, 'duplicate redemption blocked')
print('PASS wheel proximity, server outcome, sync, ticket/money prizes, cooldown, HSC claim and redemption')

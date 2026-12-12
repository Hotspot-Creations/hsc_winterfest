-- Run from resource root: texlua tests/mock_control_center_server.lua
local pos = {x=2069.3,y=3941.79,z=32.6615}
local admin=true
local now=10000
local calls={}
local handlers={}
local callback={}
Config = {ControlCenter={Center={x=2069.3,y=3941.7925,z=32.6615}, SecurityDistance=6.0}, SpiritGoal=300}
Winterfest = {Util={Global={spirit=350,celebration={active=true,cycle=2}}}}
lib={callback={register=function(n,f) callback[n]=f end}}
GetPlayerPed=function(s) return s end
GetEntityCoords=function() return pos end
IsPlayerAceAllowed=function() return admin end
GetGameTimer=function() return now end
GetPlayerName=function() return 'Admin' end
LoadResourceFile=function() return 'x' end
GetCurrentResourceName=function() return 'hsc_winterfest' end
ExecuteCommand=function(cmd) calls[#calls+1]=cmd end
TriggerClientEvent=function(...) end
RegisterNetEvent=function(n,f) handlers[n]=f end
AddEventHandler=function() end
local print_=print; print=function() end
assert(loadfile('control_center/server.lua'))()
print=print_
assert(callback['hsc_winterfest:controlcenter:get'](1).ok)
local handle=handlers['hsc_winterfest:controlcenter:action']
source=1
handle('celebration_show')
assert(calls[1]=='wfcelebrate show')
now=11001
handle('custom_start','waterfront')
assert(calls[2]=='wffireworks start waterfront')
now=12002
handle('custom_start','waterfront;quit')
assert(#calls==2,'injected command was executed')
now=13003
admin=false
handle('celebration_stop')
assert(#calls==2,'non-admin command was executed')
admin=true
now=14004
pos={x=0,y=0,z=0}
handle('celebration_stop')
assert(#calls==2,'distant command was executed')
print('control center server MOCK TEST PASSED')

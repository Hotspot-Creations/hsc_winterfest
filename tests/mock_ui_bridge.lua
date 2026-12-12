-- v0.6.8: transparent startup, lazy UI, delayed focus, and fail-safe rollback.
local src = arg[0]:match('^(.*)/tests/') or '.'
vec3 = function(x,y,z) return {x=x,y=y,z=z} end
vec4 = vec3; vector4 = vec3
local callbacks, events, focusEvents, messages, waypoints, delayed, notifications = {}, {}, {}, {}, {}, {}, {}
RegisterNUICallback = function(name, fn) callbacks[name] = fn end
AddEventHandler = function(name, fn) events[name] = fn end
GetCurrentResourceName = function() return 'HSC_Winterfest' end
IsPauseMenuActive = function() return false end
SetNuiFocus = function(a,b) focusEvents[#focusEvents+1]={a,b} end
SendNUIMessage = function(message) messages[#messages+1]=message end
SetNewWaypoint = function(x,y) waypoints[#waypoints+1]={x,y} end
RegisterCommand = function(name, fn) callbacks['command:'..name]=fn end
ExecuteCommand = function(name) assert(name=='winterfest') end
Wait = function(ms) coroutine.yield(ms) end
CreateThread = function(fn)
    local co=coroutine.create(fn)
    local ok, err=coroutine.resume(co)
    assert(ok,err)
    if coroutine.status(co)~='dead' then delayed[#delayed+1]=co end
end
lib = {callback={await=function(name)
    if name=='hsc_winterfest:core:getPassport' then return {ok=true,spirit=5,tickets=1,modules={},globalSpirit=8,spiritGoal=100} end
    return {ok=true,tickets=2,claims={}}
end},notify=function(v) notifications[#notifications+1]=v end}
dofile(src..'/shared/config.lua')
dofile(src..'/ui/client.lua')
assert(#focusEvents==0 and #messages==0,'Must not send NUI messages or take focus on client boot')
assert(HSCWinterfestUIOpen('overview')==true, 'User-requested UI must initiate preparation')
assert(#focusEvents==0, 'Preparing dashboard cannot take focus')
assert(messages[#messages].type=='prepare','First browser message must be prepare')
local result
callbacks.wfReady({},function(v) result=v end)
assert(result.ok,'Prepared browser should acknowledge ready')
assert(messages[#messages].type=='open','Prepared dashboard did not receive open')
assert(messages[#messages].totalActivityCount==13,'Visible activities must be tracked')
for _, item in ipairs(messages[#messages].catalog) do
    assert(item.key ~= 'Secrets','Secret activity must not leak into public catalog')
end
assert(#focusEvents==0,'Readiness by itself cannot take focus')
callbacks.wfVisible({},function(v) result=v end)
assert(result.ok,'Visible dashboard should be acknowledged')
assert(#focusEvents==1 and focusEvents[1][1]==true,'Focus allowed only after visibility')
callbacks.wfDashboard({},function(v) result=v end)
assert(result.ok and result.passport.spirit==5,'Dashboard must use server-authoritative state')
callbacks.wfWaypoint({name='Fair',id='wheel'},function(v) result=v end)
assert(result.ok and #waypoints==1,'Known objective must allow waypoint')
callbacks.wfWaypoint({name='Fair',id='fabricated'},function(v) result=v end)
assert(not result.ok and #waypoints==1,'Fabricated objective must be rejected')
callbacks.wfClose({},function(v) result=v end)
assert(result.ok and not focusEvents[#focusEvents][1], 'Closing must release focus')
assert(messages[#messages].type=='close','Closing must message the browser')
callbacks.wfReady({},function(v) result=v end)
assert(not result.ok,'Unsolicited ready after close must not open dashboard')
assert(HSCWinterfestUIOpen('overview')==true)
assert(messages[#messages].type=='prepare')
-- Simulate no wfReady response: timeout releases focus WITHOUT forcing ox_lib.
for _,co in ipairs(delayed) do
    if coroutine.status(co) ~= 'dead' then
        local ok,err=coroutine.resume(co)
        assert(ok,err)
    end
end
assert(focusEvents[#focusEvents][1]==false,'Preparation timeout must release focus')
assert(HSCWinterfestUIOpen('overview')==true,'Failed browser must permit a retry without forcing ox_lib')
callbacks['command:wfui'](nil,{'dashboard'})
assert(HSCWinterfestUIOpen('overview')==true, 'Manual restoration of dashboard must work')
callbacks.wfReady({},function(v) result=v end)
assert(result.ok)
for _,co in ipairs(delayed) do
    if coroutine.status(co) ~= 'dead' then
        local ok,err=coroutine.resume(co)
        assert(ok,err)
    end
end
assert(focusEvents[#focusEvents][1]==false,'Visibility timeout must release focus')
callbacks.wfLoadError({reason='Child assets unavailable'},function(v) result=v end)
assert(result.ok and focusEvents[#focusEvents][1]==false,'Explicit browser load error must release focus')
Config.UI.Enabled=false
assert(HSCWinterfestUIOpen('overview')==false, 'Disabled UI stays in fallback')
print('PASS v0.6.8 single-page UI lifecycle, spawn transparency, focus on visible, timeout recovery')
Config.UI.Enabled=true
callbacks.wfWaypoint({name='Secrets',id='bell'},function(v) result=v end)
assert(not result.ok and #waypoints==1,'Hidden objectives must never set GPS')
GlobalState={hscWinterfestMapStatus={activities={Fair={available=false,reason='Map offline'}}}}
callbacks.wfWaypoint({name='Fair',id='wheel'},function(v) result=v end)
assert(not result.ok and result.message=='Map offline' and #waypoints==1)
GlobalState=nil
function PlayerPedId() return 1 end
function IsEntityDead() return false end
vector3=vec3
function GetEntityCoords() return setmetatable({},{__sub=function() return {1,2,3,4,5,6,7,8,9,10} end}) end
callbacks.wfAction({name='Fair',id='trivia'},function(v)result=v end)
assert(not result.ok and result.message:find('Too far') and #waypoints==1,'Interaction never reroutes')
print('PASS hidden, missing map and distance rejections')
local mapped
function RegisterKeyMapping(command,_,device,key)
    assert(command=='hsc_winterfest_toggle' and device=='keyboard')
    mapped=key
end
dofile(src..'/client/main.lua')
assert(mapped=='F10' and callbacks['command:winterfest'])
Config.Keybinds.OpenUI='F7'
dofile(src..'/client/main.lua')
assert(mapped=='F7')
callbacks['command:winterfest']()
assert(HSCWinterfestUIIsOpen())
callbacks['command:hsc_winterfest_toggle']()
assert(not HSCWinterfestUIIsOpen())
events.onResourceStop(GetCurrentResourceName())
assert(focusEvents[#focusEvents][1]==false)
print('PASS command, default and configured mapping, cancel and resource stop')

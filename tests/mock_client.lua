RegisterNUICallback=function() end
-- Client smoke test: lua tests/mock_client.lua (run from package root)
local root=(... and ...~='') and ... or '.'
local commands, netEvents, contexts, shown, notices = {}, {}, {}, {}, {}
Config={}
function vec3(x,y,z) return {x=x,y=y,z=z} end
function vec4(x,y,z,w) return {x=x,y=y,z=z,w=w} end
local status = {ok=true, started=false, finished=false, step=0, total=11, chapters={},history={}}
lib={
 callback={await=function(name,delay,...)
   if name=='hsc_winterfest:os:get' then return status end
   if name=='hsc_winterfest:os:advance' then
     local action=(...)
     if action=='start' then status={ok=true,started=true,finished=false,step=1,total=11,chapters={},history={}} end
     return {ok=true,message='Mission started',state=status}
   end
 end},
 notify=function(msg) notices[#notices+1]=msg end,
 registerContext=function(context) contexts[context.id]=context end,
 showContext=function(id) shown[#shown+1]=id end,
}
function RegisterCommand(name,fn) commands[name]=fn end
function RegisterNetEvent(name,fn) netEvents[name]=fn end
function CreateThread(fn) end -- do not run persistent client loops in this smoke test
function AddEventHandler(name,fn) end
function print(...) end
function AddBlipForCoord(...) return 100 end
function DoesBlipExist(blip) return blip==100 end
function RemoveBlip(blip) end
function SetBlipSprite(...) end
function SetBlipColour(...) end
function SetBlipScale(...) end
function SetBlipAsShortRange(...) end
function BeginTextCommandSetBlipName(...) end
function AddTextComponentString(...) end
function EndTextCommandSetBlipName(...) end
function SetBlipRoute(...) end
function SetNewWaypoint(x,y) assert(type(x)=='number' and type(y)=='number') end
assert(loadfile(root..'/operation_santa/config.lua'))()
assert(loadfile(root..'/operation_santa/chapters.lua'))()
assert(loadfile(root..'/operation_santa/client.lua'))()
assert(type(commands.wfos)=='function')
assert(type(commands.wfosgps)=='function')
assert(type(commands.wfosstatus)=='function')
commands.wfos()
local menu=assert(contexts.hsc_os_journal)
assert(menu.options[1].title:find('Start Chapter 1'), 'start option should appear')
menu.options[1].onSelect()
commands.wfos()
menu=assert(contexts.hsc_os_journal)
assert(menu.options[1].title:find('Chapter 1'))
commands.wfosgps()
commands.wfosstatus()
assert(#shown>=2)
io.write('Operation Santa client smoke test: PASS (menu/start/GPS/commands)\n')

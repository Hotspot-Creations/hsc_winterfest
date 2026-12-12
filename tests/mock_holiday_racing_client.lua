function GetEntityHeading() return 90 end
vec4 = function(x,y,z,w) return {x=x,y=y,z=z,w=w} end
vector4 = vec4
-- Smoke test for #11 racing state -> route UI events; without running FiveM.
local mt
mt = {__sub=function(a,b)return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},mt)end,
      __len=function(v)return math.sqrt(v.x*v.x+v.y*v.y+v.z*v.z)end}
function vec3(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
Config={}; dofile('shared/config.lua')
local callbacks, handlers, commands, routes, removed = {}, {}, {}, {}, {}
local personalWaypointCount, routeEnabledCount, waypointCleared = 0, 0, 0
function CreateThread(_) end -- do not run the never-ending FiveM loops in texlua
function RegisterCommand(name,func)commands[name]=func end
function AddEventHandler(name,func)handlers[name]=func end
function GetGameTimer()return 12345 end
function AddBlipForCoord(x,y,z) routes[#routes+1]={x=x,y=y,z=z};return #routes end
function DoesBlipExist(b)return b~=nil end
function RemoveBlip(b)removed[#removed+1]=b end
function SetBlipSprite(...)end
function SetBlipColour(...)end
function SetBlipScale(...)end
function SetBlipRoute(...) routeEnabledCount=routeEnabledCount+1 end
function SetBlipRouteColour(...)end
function BeginTextCommandSetBlipName(...)end
function AddTextComponentString(...)end
function EndTextCommandSetBlipName(...)end
function SetNewWaypoint(...) personalWaypointCount=personalWaypointCount+1 end
function SetWaypointOff() waypointCleared=waypointCleared+1 end
function GetCurrentResourceName()return 'HSC_Winterfest' end
local synced = nil
WinterfestRacingSetTarget=function(node)synced=node end
WinterfestOpenActivity=function(name)assert(name=='Racing')end
lib={notify=function()end,callback={await=function(key)
  if key=='hsc_winterfest:racing:status' then
    return {ok=true, running=true, nextIndex=2, elapsed=5, duration=2400, best=400}
  end
  if key=='hsc_winterfest:racing:cancel' then return {ok=true,message='cancelled'} end
end}}
dofile('racing/client.lua')
lib.registerContext=function()end; lib.showContext=function()end
local cp1 = Config.Activities.Racing.Nodes[2]
handlers['hsc_winterfest:racing:result']({ok=true,raceRoute='short',raceNextId=cp1.id,waypoint=cp1.coords,raceElapsed=0},'start')
assert(synced==cp1 and #routes==1,'start sets blip and shares target')
assert(routeEnabledCount==1 and personalWaypointCount==0 and waypointCleared==1, 'orange GPS never creates a second purple waypoint')
commands.wfracestatus()
assert(#routes==1,'status refresh does not create duplicate marker')
commands.wfracecancel()
assert(synced==nil and #removed==1,'cancel must clean up race blip')
handlers['hsc_winterfest:racing:result']({ok=true,raceRoute='short',raceNextId=cp1.id,waypoint=cp1.coords,raceElapsed=0},'start')
handlers['hsc_winterfest:racing:result']({ok=true,raceFinished=true},'finish')
assert(synced==nil and #removed==2,'finish cleans up marker')
commands.wfrace()
assert(type(commands.wfracegps)=='function')
commands.wfracegps()
assert(personalWaypointCount == 0, 'race gps command should not make purple waypoint')
assert(type(commands.wfracepoint)=='function' and type(commands.wfraceexport)=='function')
Config.Testing = {Enabled=true}
function PlayerPedId() return 1 end
function GetVehiclePedIsIn(...) return 0 end
function GetEntityCoords(_) return vec3(12.12, 45.45, 30.3) end
commands.wfracepoint(nil,{'start'})
commands.wfracepoint(nil,{})
commands.wfracepoint(nil,{'finish'})
commands.wfraceexport(nil,{})

print('PASS Holiday Racing client: route blip, status, cancel, finish and commands')

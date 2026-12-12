local root = ((arg and arg[0]) or ''):gsub('\\','/'):match('^(.-)/tests/[^/]+$') or '.'
local function vec3(x,y,z)
 return setmetatable({x=x,y=y,z=z},{
 __sub=function(a,b)return vec3(a.x-b.x,a.y-b.y,a.z-b.z)end,
 __len=function(t)return math.sqrt(t.x*t.x+t.y*t.y+t.z*t.z)end})
end
Config={Activities={Racing={Enabled=true,Nodes={
 {id='start',coords=vec3(0,0,0)},{id='cp1',coords=vec3(10,0,0)},{id='finish',coords=vec3(20,0,0)}},
 Routes={perimeter={Enabled=true,Nodes={{id='start',coords=vec3(0,10,0)},
 {id='cp1',coords=vec3(10,10,0)},{id='finish',coords=vec3(20,10,0)}}}}}}}
Config.Testing={Enabled=false}
assert(loadfile(root..'/racing/routes.lua'))()
local contexts, commands, events, blips={},{},{},{}
lib={notify=function()end,registerContext=function(v)contexts[v.id]=v end,
 showContext=function(id) assert(contexts[id])end,
 callback={await=function()return {ok=true,running=false,routes={short={},perimeter={}}}end}}
AddEventHandler=function(name,fn)events[name]=fn end
RegisterCommand=function(name,fn)commands[name]=fn end
CreateThread=function()end
GetGameTimer=function()return 20000 end
PlayerPedId=function()return 1 end
GetEntityCoords=function()return vec3(500,500,0) end
AddBlipForCoord=function()local a={};blips[#blips+1]=a;return a end
DoesBlipExist=function()return true end
RemoveBlip=function()end
SetBlipSprite=function()end
SetBlipColour=function()end
SetBlipScale=function()end
SetWaypointOff=function()end
SetBlipRoute=function(b,enabled)b.route=enabled end
SetBlipRouteColour=function()end
SetNewWaypoint=function()error('purple waypoint should not be used')end
BeginTextCommandSetBlipName=function()end
AddTextComponentString=function()end
EndTextCommandSetBlipName=function()end
assert(loadfile(root..'/racing/client.lua'))()
assert(commands.wfraces and commands.wfracegps and commands.wfracepoint and commands.wfraceexport)
commands.wfraces()
assert(#contexts.hsc_wf_races.options==2)
contexts.hsc_wf_races.options[2].onSelect()
assert(#blips==1 and blips[1].route,'Only one orange route should be drawn')
commands.wfracegps(nil,{'short'})
assert(#blips==2 and blips[2].route)
print('PASS client race chooser and orange-only route')

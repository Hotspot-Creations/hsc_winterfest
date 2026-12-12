local root = ((arg and arg[0]) or ''):gsub('\\','/'):match('^(.-)/tests/[^/]+$') or '.'
local function vec3(x,y,z)
    return setmetatable({x=x,y=y,z=z},{
        __sub=function(a,b)return vec3(a.x-b.x,a.y-b.y,a.z-b.z)end,
        __len=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end
    })
end
Config={Testing={Enabled=false},Activities={Racing={Enabled=true,
    Nodes={{id='start',coords=vec3(0,0,0)},{id='cp1',coords=vec3(50,0,0)},{id='finish',coords=vec3(100,0,0)}},
    Routes={short={Title='Holiday Sprint'},perimeter={Enabled=true,Title='San Andreas Perimeter Rally',
        Nodes={{id='start',coords=vec3(0,100,0)},{id='cp1',coords=vec3(50,100,0)},{id='finish',coords=vec3(100,100,0)}}}}
}}}
assert(loadfile(root..'/racing/routes.lua'))()
local contexts,commands,events,blips,actions,notices={},{},{},{},{},{}
local position=vec3(500,500,0)
local vehicle=0
lib={notify=function(v)notices[#notices+1]=v end,registerContext=function(v)contexts[v.id]=v end,
    showContext=function(id)assert(contexts[id], 'menu not registered')end,
    callback={await=function()return {ok=true,running=false,routes={short={},perimeter={}}}end}}
AddEventHandler=function(n,fn)events[n]=fn end
RegisterCommand=function(n,fn)commands[n]=fn end
CreateThread=function()end
GetGameTimer=function()return 20000 end
PlayerPedId=function()return 1 end
GetEntityCoords=function()return position end
GetVehiclePedIsIn=function()return vehicle end
GetPedInVehicleSeat=function()return 1 end
WinterfestPerformActivity=function(name,id)actions[#actions+1]={name,id} end
AddBlipForCoord=function() local b={};blips[#blips+1]=b;return b end
DoesBlipExist=function()return true end
RemoveBlip=function()end
SetBlipSprite=function()end
SetBlipColour=function()end
SetBlipScale=function()end
SetWaypointOff=function()end
SetBlipRoute=function(b,v)b.route=v end
SetBlipRouteColour=function()end
SetNewWaypoint=function()error('A duplicate purple GPS was created')end
BeginTextCommandSetBlipName=function()end
AddTextComponentString=function()end
EndTextCommandSetBlipName=function()end
assert(loadfile(root..'/racing/client.lua'))()
assert(type(commands.wfraces)=='function')
commands.wfraces()
local ctx=contexts.hsc_wf_races
assert(#ctx.options==2,'Both races should be available to choose')
assert(ctx.options[1].title=='Holiday Sprint' and ctx.options[2].title=='San Andreas Perimeter Rally')
assert(ctx.options[1].description:find('Navigate to start',1,true))
ctx.options[2].onSelect()
assert(#actions==0 and #blips==1 and blips[1].route,'Remote choice should navigate, not start')
position=vec3(0,0,0)
commands.wfraces()
ctx=contexts.hsc_wf_races
assert(ctx.options[1].description:find('Start here',1,true))
ctx.options[1].onSelect()
assert(#actions==0,'Not in a vehicle must not start a race')
vehicle=44
commands.wfraces()
contexts.hsc_wf_races.options[1].onSelect()
assert(#actions==1 and actions[1][1]=='Racing' and actions[1][2]=='race_short_start', 'Choosing short at start should start short')
commands.wfraces()
contexts.hsc_wf_races.options[2].onSelect()
assert(#actions==1,'Choosing distant perimeter must only navigate')
position=vec3(0,100,0)
commands.wfraces()
assert(contexts.hsc_wf_races.options[2].description:find('Start here',1,true))
contexts.hsc_wf_races.options[2].onSelect()
assert(#actions==2 and actions[2][2]=='race_perimeter_start', 'Choosing perimeter at its start should start perimeter')
assert(#blips>=2 and blips[#blips].route,'Expected a single scripted orange route')
print('PASS player-facing race chooser, no config switching, near/far start flow, and driver authorization')

local base = assert(arg[0]:match('(.*/)'))
local vecMeta = {}
function vecMeta.__sub(a,b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},vecMeta) end
function vecMeta.__len(a) return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z) end
function vecMeta.__add(a,b) return setmetatable({x=a.x+b.x,y=a.y+b.y,z=a.z+b.z},vecMeta) end
function vec3(x,y,z) return setmetatable({x=x,y=y,z=z},vecMeta) end
function vec4(x,y,z,w) return {x=x,y=y,z=z,w=w} end
Config={Activities={Celebration={Enabled=true,Nodes={{label='Festival',coords=vec3(0,0,0)}},
    FireworksLocations={vec3(100,100,10)},Show={BurstsPerWave=2, PlatformLaunchSpacingMs=0,MaxPlatformShotsPerWave=24},
    FireworkPlatforms={
        {Name='Large',Center=vec4(100,100,10,90),Length=12,Width=5,Rows=4,Columns=5,LaunchesPerWave=4},
        {Name='Medium',Center=vec4(100,120,10,0),Length=7,Width=4,Rows=3,Columns=4,LaunchesPerWave=3},
        {Name='Small',Center=vec4(100,140,10,0),Length=4,Width=4,Rows=2,Columns=2,LaunchesPerWave=2},
    }}}}
local events, commands, pts, notifications = {}, {}, {}, 0
function RegisterNetEvent(n,f) events[n]=f end
function RegisterCommand(n,f) commands[n]=f end
function TriggerEvent(n,...) end
function AddEventHandler(n,f) end
function CreateThread(fn) fn() end
function Wait(ms)
    if ms == 0 and commands.wfplatformpreview then commands.wfplatformpreview() end
end
function GetGameTimer() return 0 end
function RequestNamedPtfxAsset(s) end
function HasNamedPtfxAssetLoaded(s) return true end
function UseParticleFxAssetNextCall(s) end
function StartParticleFxNonLoopedAtCoord(effect,x,y,z,rx,ry,rz,scale) pts[#pts+1]={x=x,y=y,z=z,scale=scale};return true end
function PlayerPedId() return 1 end
function GetEntityCoords() return vec3(100,100,10) end
function GetEntityHeading() return 90 end
function GetCurrentResourceName() return 'hsc_winterfest' end
local previewMarkers = 0
function DrawMarker() previewMarkers=previewMarkers+1 end
function SetNewWaypoint(x,y) end
lib={notify=function() notifications=notifications+1 end,
    callback={await=function() return {ok=true,celebration=true,globalSpirit=200,spiritGoal=1000} end},
    registerContext=function() end,showContext=function() end}
assert(loadfile(base..'../celebration/client.lua'))()
assert(commands.wfplatformrecord and commands.wfplatformpreview)
commands.wfplatformrecord(0,{'large'})
events['hsc_winterfest:celebration:wave'](1,6)
assert(#pts==18, '4+3+2 times two bursts = 18, got '..#pts)
local seenL,seenM,seenS=0,0,0
for _,p in ipairs(pts) do
    if p.y<110 then seenL=seenL+1 elseif p.y<130 then seenM=seenM+1 else seenS=seenS+1 end
end
assert(seenL==8 and seenM==6 and seenS==4,('group counts wrong %d %d %d'):format(seenL,seenM,seenS))
for _,p in ipairs(pts) do assert(p.x > 90 and p.x < 110 and p.y>89 and p.y<145 and p.z==10.5) end
-- ensure old fallback works without platform groups
Config.Activities.Celebration.FireworkPlatforms = {}
pts={}
events['hsc_winterfest:celebration:wave'](2,6)
assert(#pts==2, 'fallback remains two old firework effects')
Config.Activities.Celebration.Show.Mode='external'
pts={}
events['hsc_winterfest:celebration:wave'](3,6)
assert(#pts==0,'external mode suppresses internal fireworks')
print('PASS: platform centers, grouped launches, spacing and wave count')

-- Offline mock for the particle stage and player status menu.
local base = assert(arg[0]:match('(.*/)'))
local vecMeta = {}
function vecMeta.__sub(a,b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}, vecMeta) end
function vecMeta.__len(a) return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z) end
function vecMeta.__add(a,b) return setmetatable({x=a.x+b.x,y=a.y+b.y,z=a.z+b.z}, vecMeta) end
function vec3(x,y,z) return setmetatable({x=x,y=y,z=z}, vecMeta) end
Config={Activities={Celebration={Enabled=true,Nodes={{label='Festival',coords=vec3(100,100,30)}},
    FireworksLocations={vec3(100,101,45),vec3(98,100,45)}, Show={BurstsPerWave=2} }}}
local events,commands,particles,notifications,hook = {},{},0,0,0
function RegisterNetEvent(name,fn) events[name]=fn end
function RegisterCommand(name,fn) commands[name]=fn end
function AddEventHandler(name,fn) end
function TriggerEvent(name,...) if name=='hsc_winterfest:celebration:stage' then hook=hook+1 end end
function CreateThread(fn) fn() end
function Wait(ms) end
function GetGameTimer() return 0 end
function RequestNamedPtfxAsset(s) end
function HasNamedPtfxAssetLoaded(s) return true end
function UseParticleFxAssetNextCall(s) end
function StartParticleFxNonLoopedAtCoord(effect,x,y,z,rx,ry,rz,scale) particles=particles+1;return true end
function PlayerPedId() return 1 end
function GetEntityCoords() return vec3(100,100,30) end
function SetNewWaypoint(x,y) end
lib={notify=function(data) notifications=notifications+1 end,
    callback={await=function() return {ok=true,celebration=true,globalSpirit=200,spiritGoal=1000} end},
    registerContext=function(data) assert(data.options[2].onSelect) end,
    showContext=function() end }
assert(loadfile(base..'../celebration/client.lua'))()
assert(events['hsc_winterfest:celebration:wave'])
events['hsc_winterfest:celebration:wave'](1,6)
assert(particles==4 and hook==1,'2 burst locations x 2 bursts')
Config.Activities.Celebration.Show.Mode='external'
events['hsc_winterfest:celebration:wave'](2,6)
assert(particles==4 and hook==2,'external mode skips native particles but sends hook')
commands.wfcelebration()
assert(events['hsc_winterfest:core:localFireworks'])
print('PASS: nearby waves, built-in/external mode, custom stage hook, status command')

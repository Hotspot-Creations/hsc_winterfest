-- Mock scene lifecycle: only the current clue gets a local object, cleanup on progress/stop.
local function vec(x,y,z)
    return setmetatable({x=x,y=y,z=z},{
        __sub=function(a,b) return vec(a.x-b.x,a.y-b.y,a.z-b.z) end,
        __len=function(a) return math.sqrt(a.x^2+a.y^2+a.z^2) end
    })
end
local n1={id='paper',label='Card',coords=vec(1,2,3)}
local n2={id='bell',label='Bell',coords=vec(1,2,3)}
Config={Activities={Secrets={Enabled=true,Nodes={n1,n2}}}}
local serverProgress={step=1,done={},completed=false}
local loop, events={},{}
local props,alive,removed={}, {},0
lib={callback={await=function() return {ok=true,progress=serverProgress} end},
    notify=function() end,registerContext=function() end,showContext=function() end}
function RegisterCommand() end
function RegisterNetEvent(name,fn) events[name]=fn end
function AddEventHandler(name,fn) events[name]=fn end
function CreateThread(fn) loop=fn end
local attempts=0
function Wait() attempts=attempts+1 if attempts>3 then error('STOP_TEST_LOOP') end end
function GetGameTimer() return 55000 end
function PlayerPedId() return 1 end
function IsEntityDead() return false end
function GetEntityCoords() return vec(1,2,3) end
function GetHashKey(s) return 123 end
function IsModelInCdimage() return true end
function IsModelValid() return true end
function RequestModel() end
function HasModelLoaded() return true end
function CreateObjectNoOffset(hash,x,y,z,net,mission,dynamic)
    assert(net==false and mission==false,'Secret object should be local')
    local id=#props+1
    props[#props+1]={id=id,hash=hash,x=x,y=y,z=z}
    alive[id]=true
    return id
end
function SetModelAsNoLongerNeeded() end
function PlaceObjectOnGroundProperly() end
function SetEntityHeading() end
function SetEntityCollision(ent,on)
    assert(on==false,'Hidden present collision should be disabled')
end
function FreezeEntityPosition() end
function DoesEntityExist(ent) return alive[ent] or false end
function SetEntityAsMissionEntity() end
function DeleteEntity(ent) removed=removed+1; alive[ent]=nil end
function GetCurrentResourceName() return 'hsc_winterfest' end
function DrawMarker() end

dofile(arg[1] or 'secrets/client.lua')
assert(type(loop)=='function','World thread missing')
local ok,err=pcall(loop)
assert(not ok and tostring(err):find('STOP_TEST_LOOP'),'Mock game loop did not run')
assert(#props==1 and alive[1], 'Initial clue prop missing or duplicated')
serverProgress={step=2,done={paper=true},completed=false}
events['hsc_winterfest:secrets:refresh']()
assert(not alive[1] and removed==1,'Old clue did not unload after progress')
events['onResourceStop']('hsc_winterfest')
assert(removed==1,'Resource stop should not duplicate prop deletion')
print('PASS: local current-clue prop, non-solid, transition cleanup, resource cleanup')

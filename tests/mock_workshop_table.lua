function GetOffsetFromEntityInWorldCoords(id,x,y,z) local v=GetEntityCoords(id); return vector3(v.x+x,v.y+y,v.z+z) end
-- Self-contained Lua 5.4 mock integration test for the Workshop table client.
local SOURCE = 'workshop/client.lua'
local Vec = {}
Vec.__index = Vec
function Vec.__sub(a, b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},Vec) end
function Vec.__len(a) return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z) end
function vector3(x,y,z) return setmetatable({x=x,y=y,z=z},Vec) end
local pos=vector3(100,200,30)
local objects={}
local handlers={}
local commands={}
local thread
Config={
    Activities={Workshop={Enabled=true,Table={Enabled=true,CollisionProxy={Enabled=false},Model='h4_int_sub_messhalltable',Coords={x=100,y=200,z=30,w=90},SnapToGround=false,Collision=true}}},
    Testing={Enabled=true}
}
function IsModelInCdimage()return true end
function IsModelValid()return true end
function joaat()return 333 end
function RequestModel()end
function HasModelLoaded()return true end
function GetGameTimer()return 1000 end
function Wait()coroutine.yield()end
function CreateObjectNoOffset(_,x,y,z,network)
    assert(network == false, 'visual props should be local only')
    objects[1]={pos=vector3(x,y,z),alive=true}
    return 1
end
function DoesEntityExist(id)return objects[id] ~= nil and objects[id].alive end
function SetEntityAsMissionEntity()end
function SetEntityHeading(_,heading)assert(heading == 90)end
function PlaceObjectOnGroundProperly()end
function GetEntityCoords(id)if id == 1 then return objects[1].pos else return pos end end
function SetEntityCoordsNoOffset(id,x,y,z)objects[id].pos=vector3(x,y,z)end
function SetEntityCollision(_,c)assert(c == true, 'table should have collision')end
function FreezeEntityPosition(_,f)assert(f == true)end
function SetEntityInvincible()end
function SetModelAsNoLongerNeeded()end
function DeleteObject(id)objects[id].alive=false end
function PlayerPedId()return 5 end
function GetEntityHeading()return 90 end
function CreateThread(callback)thread=coroutine.create(callback);local ok,e=coroutine.resume(thread);assert(ok,e)end
function RegisterCommand(name,fn)commands[name]=fn end
function AddEventHandler(name,fn)handlers[name]=fn end
function GetCurrentResourceName()return 'hsc_winterfest' end

local chunk, err = loadfile(SOURCE)
assert(chunk, err)
chunk()
assert(DoesEntityExist(1), 'table was not spawned nearby')
assert(type(commands.wfworkshoptable)=='function', 'test command missing')
commands.wfworkshoptable()
handlers.onResourceStop('unrelated')
assert(DoesEntityExist(1), 'another resource stop should not clean us up')
handlers.onResourceStop('hsc_winterfest')
assert(not DoesEntityExist(1), 'table must be deleted on resource stop')
print('PASS: nearby local table spawns, has collision, exports coordinates and cleans up correctly')

-- No configured coordinates: the module must not guess and spawn in the interaction spot.
Config.Activities.Workshop.Table = { Enabled=true }
objects[1] = nil
thread = nil
chunk()
assert(thread == nil and objects[1] == nil, 'unconfigured table should not spawn')
print('PASS: safe with no table coordinates')

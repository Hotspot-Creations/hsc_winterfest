-- Run from the extracted patch root: texlua HSC_Winterfest/tests/mock_workshop_collision.lua
local source = 'workshop/client.lua'
local Vec = {}
Vec.__index = Vec
function Vec.__sub(a, b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}, Vec) end
function Vec.__len(a) return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z) end
function vector3(x,y,z) return setmetatable({x=x,y=y,z=z}, Vec) end
local tableHash, boxHash = 100, 200
local alive = {}; local nextId = 0; local thread; local handlers = {}
local userPos = vector3(101,200,30)
local function count(kind)
 local n=0; for _,e in pairs(alive) do if e.existing and (not kind or e.hash==kind) then n=n+1 end end
 return n
end
Config = {Testing={Enabled=true},Activities={Workshop={Enabled=true,Table={
 Enabled=true, Model='h4_int_sub_messhalltable', Collision=true,
 Stations={{Coords={x=100,y=200,z=30,w=25}},{Coords={x=104,y=200,z=30,w=25}}},
 CollisionProxy={Enabled=true,Model='prop_box_wood02a',MaxParts=16}
}}}}
function joaat(name) if name=='h4_int_sub_messhalltable' then return tableHash end if name=='prop_box_wood02a' then return boxHash end error(name) end
function IsModelInCdimage() return true end
function IsModelValid() return true end
function RequestModel() end
function HasModelLoaded() return true end
function GetGameTimer()return 10 end
function Wait()coroutine.yield()end
function GetModelDimensions(h)
 if h==tableHash then return vector3(-1.4,-0.6,0),vector3(1.4,0.6,0.8) end
 if h==boxHash then return vector3(-0.5,-0.5,-0.5),vector3(0.5,0.5,0.5) end
 error('invalid model')
end
function CreateObjectNoOffset(hash,x,y,z,isNetwork)
 assert(isNetwork==false,'All spawned objects must be local')
 nextId=nextId+1
 alive[nextId]={existing=true,pos=vector3(x,y,z),hash=hash,heading=0,visible=true}
 return nextId
end
function DoesEntityExist(id) return alive[id] and alive[id].existing end
function SetEntityAsMissionEntity() end
function SetEntityHeading(id,h) assert(DoesEntityExist(id)); alive[id].heading=h end
function GetEntityHeading(id) if id and alive[id] then return alive[id].heading end return 25 end
function GetOffsetFromEntityInWorldCoords(id,x,y,z)
 local t=alive[id]; assert(t and t.hash==tableHash,'proxy must be offset from visual table')
 local r=math.rad(t.heading)
 return vector3(t.pos.x+x*math.cos(r)-y*math.sin(r),t.pos.y+x*math.sin(r)+y*math.cos(r),t.pos.z+z)
end
function PlaceObjectOnGroundProperly() end
function GetEntityCoords(id) if alive[id] then return alive[id].pos end return userPos end
function SetEntityCoordsNoOffset(id,x,y,z)alive[id].pos=vector3(x,y,z)end
function SetEntityCollision(id,on) assert(DoesEntityExist(id));alive[id].collision=on end
function SetEntityVisible(id,visible) alive[id].visible=visible end
function SetEntityAlpha(id,alpha) alive[id].alpha=alpha end
function FreezeEntityPosition(id,value) assert(value and DoesEntityExist(id));alive[id].frozen=value end
function SetEntityInvincible() end
function SetModelAsNoLongerNeeded() end
function DeleteObject(id) alive[id].existing=false end
function PlayerPedId() return 999 end
function CreateThread(fn) thread=coroutine.create(fn);local ok,err=coroutine.resume(thread);assert(ok,err)end
function RegisterCommand() end
function AddEventHandler(name,fn)handlers[name]=fn end
function GetCurrentResourceName() return 'hsc_winterfest' end
local chunk,err=loadfile(source);assert(chunk,err)
chunk()
assert(count(tableHash)==2,'Expected two visible tables')
assert(count(boxHash)>=2,'Expected invisible physical collision props for both tables')
for _,ent in pairs(alive) do
 if ent.existing then
  assert(ent.collision==true,'Collision should be enabled')
  assert(ent.frozen==true,'All props should be frozen')
  if ent.hash==boxHash then assert(ent.visible==false and ent.alpha==0,'Proxy must be invisible') end
 end
end
print('PASS: Two visual tables spawn with independently positioned invisible collision props')
handlers.onResourceStop('another')
assert(count() > 0,'Other resource stop should not delete props')
handlers.onResourceStop('hsc_winterfest')
assert(count()==0,'Resource stop should delete tables and all proxies')
print('PASS: Resource stop deletes all collision props and visual tables')

userPos=vector3(101,200,30)
Config.Activities.Workshop.Table.CollisionProxy.Enabled=false
thread=nil; chunk()
assert(count(tableHash)==2 and count(boxHash)==0,'Proxy opt-out should work')
handlers.onResourceStop('hsc_winterfest')
assert(count()==0)
print('PASS: Collision stand-ins can be disabled through config')

Config.Activities.Workshop.Table.CollisionProxy.Enabled=true
thread=nil; chunk()
assert(count(boxHash)>=2)
userPos=vector3(1000,2000,30)
local ok, errorText=coroutine.resume(thread);assert(ok,errorText)
assert(count()==0,'Streaming out should delete props')
print('PASS: Stream-out removes tables and collision props together')

Config.Activities.Workshop.Table.Stations={}
thread=nil; chunk()
assert(thread==nil,'No configured stations should not spawn anything')
print('PASS: Missing station coordinates are ignored safely')

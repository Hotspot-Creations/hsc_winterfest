-- Mocked #14 server state-machine: no FiveM server required.
local fakeTime=1000
os.time=function() return fakeTime end
local saved={modules={Rescues={done={}}},spirit=0}
local N={
    {id='dispatch',label='Dispatch',coords={x=0,y=0,z=0}},
    {id='hiker',label='Hiker',coords={x=1,y=1,z=0}},
    {id='motorist',label='Motorist',coords={x=2,y=2,z=0}}
}
local vecmt={}
vecmt.__sub=function(a,b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},vecmt) end
vecmt.__len=function(a) return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z) end
for _,node in ipairs(N) do setmetatable(node.coords,vecmt) end
local cfg={Enabled=true,Type='rescue',Nodes=N,Reward=65,CompletionReward=160,
    MinimumRescueSeconds=2,RescueGameplay={MinAidSeconds=1,MinReturnSeconds=5}}
Config={Activities={Rescues=cfg},ActivityServerDistance=6}
local callbacks,events={},{ }
local pos=N[1].coords
lib={callback={register=function(n,f) callbacks[n]=f end}}
function RegisterNetEvent(n,f) events[n]=f end
function AddEventHandler(n,f) events[n]=f end
function GetPlayerPed(src) return 1 end
function GetEntityCoords(ped) return pos end
function GetEntityHealth(ped) return 200 end
local stateMod=saved.modules.Rescues
local U={
    Fail=function(s) return {ok=false,message=s} end,
    AwardResult=function(state,cfg,value,msg,effect)
        state.spirit=state.spirit+value
        return {ok=true,added=value,effect=effect,message=msg}
    end,
    FindNext=function(cfg,m,first) for i=first,#cfg.Nodes do if not m.done[cfg.Nodes[i].id] then return cfg.Nodes[i] end end end,
    CompletedCount=function(m) local n=0 for _,yes in pairs(m.done) do if yes then n=n+1 end end return n end,
    NodeById=function(cfg,id) for _,n in ipairs(cfg.Nodes) do if n.id==id then return n end end end,
    PlayerLoad=function(src) return 'key','license',saved end,
    ModuleState=function(state,name) return state.modules[name] end,
}
Winterfest={Util=U,Register=function(name,kind,processor) assert(name=='Rescues' and kind=='rescue') process=processor end}
dofile(arg[1] or 'rescues/server.lua')
local function go(node,reply) return process(1,'Rescues',cfg,stateMod,saved,node,1,reply) end
local function must(x,msg) assert(x,msg) end
local function takeCall()
    pos=N[1].coords
    local r=go(N[1])
    must(r.ok and r.rescuePhase=='find','Dispatch assignment failed')
    return r.rescueId
end
local function aidAndEscort(id)
    local node = U.NodeById(cfg,id)
    pos=node.coords
    must(not go(node,'wrong').ok,'Token bypassed')
    local r=callbacks['hsc_winterfest:rescues:beginAid'](1,id)
    must(r.ok and r.token,'Aid begin failed')
    must(not go(node,r.token).ok,'Instant aid bypassed')
    fakeTime=fakeTime+2
    r=go(node,r.token)
    must(r.ok and r.rescuePhase=='return','Aid completion failed')
    must(not go(node,r.token).ok,'Token was reusable')
    pos=N[1].coords
    must(not go(N[1],'escort-arrived').ok,'Instant return bypassed')
    fakeTime=fakeTime+6
    must(not go(N[1],'').ok,'Escort token bypassed')
    r=go(N[1],'escort-arrived')
    must(r.ok,'Dispatch check-in failed')
end
must(takeCall()=='hiker','First order wrong')
pos=N[2].coords
must(not callbacks['hsc_winterfest:rescues:beginAid'](1,'hiker').ok,'Trip time check failed')
fakeTime=fakeTime+3
aidAndEscort('hiker')
must(stateMod.done.hiker and saved.spirit==65,'First reward incorrect')
must(takeCall()=='motorist','Second order wrong')
fakeTime=fakeTime+3
aidAndEscort('motorist')
must(stateMod.completed and saved.spirit==65*2+160,'Completion reward incorrect')
must(not go(N[1],'escort-arrived').ok,'Repeat completion bypassed')
print('PASS: assignment -> aid session -> escort return -> one-time rewards -> completion')

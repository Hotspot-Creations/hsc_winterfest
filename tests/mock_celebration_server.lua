-- Offline mock tests for v0.6.44. Run: texlua tests/mock_celebration_server.lua
local base = assert(arg[0]:match('(.*/)'))
Config = { SpiritGoal = 1000, Activities = { Celebration = { Enabled = true, Type='celebration', Reward=50,
    Show={ LaunchMode='waves',CountdownSeconds=1,Waves=3,WaveIntervalMs=1000 } } } }
local global = { spirit=0, celebration={active=false,cycle=0} }
local commands, events, tasks, saves, proc = {}, {}, {}, 0
local function tally(name)
    local count=0
    for _,event in ipairs(events) do if event.name==name then count=count+1 end end
    return count
end
Winterfest = { Util = {
    Fail = function(m) return {ok=false,message=m} end,
    AwardResult = function(state,cfg,amount,message,effect)
        state.spirit = (state.spirit or 0)+amount
        return {ok=true,added=amount,effect=effect,message=message}
    end,
    Global=global,
    SaveGlobal=function() saves=saves+1 end
}, Register = function(name,typ,f) assert(name=='Celebration' and typ=='celebration');proc=f end }
function RegisterCommand(name,f) commands[name]=f end
function IsPlayerAceAllowed(src) return src==23 end
function TriggerClientEvent(name,src,...)
    events[#events+1]={name=name,src=src,args={...}}
end
function CreateThread(fn) tasks[#tasks+1]=fn end
function Wait(ms) assert(ms>=0) end
assert(loadfile(base..'../celebration/server.lua'))()
assert(commands.wfcelebrate)
commands.wfcelebrate(24,{'start'}) -- no permission
assert(global.celebration.active==false)
commands.wfcelebrate(23,{'start'}) -- authorized but goal not reached
assert(global.celebration.active==false)
commands.wfcelebrate(0,{'start'}) -- console override
assert(global.celebration.active and global.celebration.cycle==1 and saves==1)
assert(tally('hsc_winterfest:core:celebrate')==1)
assert(tally('hsc_winterfest:celebration:countdown')==1)
commands.wfcelebrate(0,{'start'}) -- must NOT increment cycle
assert(global.celebration.cycle==1 and saves==1)
commands.wfcelebrate(0,{'show'}) -- active show must refuse overlap
assert(tally('hsc_winterfest:celebration:countdown')==1)
for _,task in ipairs(tasks) do task() end
assert(tally('hsc_winterfest:celebration:wave')==3)
assert(tally('hsc_winterfest:celebration:showEnded')==1)
local state, m = {spirit=0}, {done={}}
assert(proc(23,'Celebration',Config.Activities.Celebration,m,state).ok)
assert(state.spirit==50 and m.lastCycle==1)
assert(not proc(23,'Celebration',Config.Activities.Celebration,m,state).ok)
commands.wfcelebrate(0,{'show'}) -- after show, replay: no extra cycle
assert(tally('hsc_winterfest:celebration:countdown')==2)
assert(global.celebration.cycle==1)
commands.wfcelebrate(0,{'stop'})
assert(global.celebration.active==false and saves==2)
tasks[#tasks]() -- canceled show cannot emit waves
assert(tally('hsc_winterfest:celebration:wave')==3)
assert(not proc(23,'Celebration',Config.Activities.Celebration,m,state).ok)
commands.wfcelebrate(0,{'start'})
assert(global.celebration.cycle==2)
assert(proc(23,'Celebration',Config.Activities.Celebration,m,state).ok)
assert(state.spirit==100)
print('PASS: perms, Spirit goal, console override, one cycle, waves, replay, stop cancellation, one reward per cycle')

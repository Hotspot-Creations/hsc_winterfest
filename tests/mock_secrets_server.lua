-- Isolated server module tests, without FiveM runtime
local fakeTime = 1000
os.time = function() return fakeTime end
local cfg = {Enabled=true,Type='story',Reward=15,CompletionReward=0,RevealGPS=false, Nodes={}}
for _,id in ipairs({'paper','bell','postcard','claim'}) do
    cfg.Nodes[#cfg.Nodes+1] = {id=id,label=id,coords={x=1,y=2,z=3}}
end
Config = {Activities={Secrets=cfg}}
local saveCount = 0
local global = {claims={}}
local m, state = {step=1,done={}}, {spirit=0}
local adminCommands = {}
function RegisterCommand(name, fn) adminCommands[name] = fn end
function GetPlayerName(src) return 'Test Player' end
function IsPlayerAceAllowed(src, permission) return false end
local U = {
    Global=global, Season='2026',
    PlayerKey=function(src) return 'key','license:unit-test' end,
    SaveGlobal=function() saveCount=saveCount+1 end,
    Fail=function(msg) return {ok=false,message=msg} end,
    AwardResult=function(state,cfg,points,msg,effect)
        state.spirit=state.spirit+points
        return {ok=true,added=points,message=msg,effect=effect}
    end,
}
local process
Winterfest={Util=U,Register=function(name,kind,callback)
    assert(name=='Secrets' and kind=='story')
    process=callback
end}
Winterfest.Patterns={Story=function(src,name,cfg,m,state,node,idx,reply,onComplete)
    if m.completed or idx ~= m.step then return U.Fail('Locked clue') end
    if m.lastAdvance and fakeTime - m.lastAdvance < 2 then return U.Fail('Too fast') end
    m.done[node.id]=true
    m.step=m.step+1
    m.lastAdvance=fakeTime
    if m.step > #cfg.Nodes then
        m.completed=true
        return onComplete(src,name,cfg,m,state,node,idx,reply)
    end
    local r=U.AwardResult(state,cfg,cfg.Reward,'Clue advanced','clue')
    r.waypoint=cfg.Nodes[m.step].coords
    return r
end}

dofile(arg[1] or 'secrets/server.lua')
assert(type(process)=='function','Secrets handler not registered')
assert(type(adminCommands.wfclaim)=='function','Admin claim check missing')
assert(not process(5,'Secrets',cfg,m,state,cfg.Nodes[2],2,'' ).ok,'Out-of-order clue accepted')
for i,node in ipairs(cfg.Nodes) do
    fakeTime=fakeTime+3
    local result=process(5,'Secrets',cfg,m,state,node,i,'')
    assert(result.ok, 'Expected valid clue '..i)
    assert(result.waypoint==nil,'A secret waypoint was leaked for clue '..i)
    if i==4 then
        assert(result.effect=='secret','Final reward effect should open claim dialog')
        assert(result.message:find('REQUEST the 50%% discount'), 'Manual offer language missing')
    end
end
assert(m.completed and m.step==5,'Trail did not complete')
assert(m.claimId:match('^HSC%-WF%-2026%-%d%d%d%d%d%d$'),'Claim reference format invalid')
local ref=m.claimId
assert(global.claims[ref].license=='license:unit-test','Claim license missing')
assert(state.spirit==60,'Spirit payout changed')
assert(not process(5,'Secrets',cfg,m,state,cfg.Nodes[4],4,'').ok, 'Second completion accepted')
assert(m.claimId==ref and state.spirit==60,'Duplicate reward or reference')
adminCommands.wfclaim(5,{'verify',ref})
assert(not global.claims[ref].verified,'Non-admin verification accepted')
adminCommands.wfclaim(0,{ref})
adminCommands.wfclaim(0,{'verify',ref})
assert(global.claims[ref].verified and global.claims[ref].verifiedAt==fakeTime,'Console verification failed')
local once=saveCount
adminCommands.wfclaim(0,{'verify',ref})
assert(saveCount==once,'Repeat verification unexpectedly saved')
cfg.RevealGPS=true
m={step=1,done={}}; fakeTime=fakeTime+3
local r=process(5,'Secrets',cfg,m,state,cfg.Nodes[1],1,'')
assert(r.ok and r.waypoint,'Legacy GPS opt-in is broken')
print('PASS: 4 ordered clues, hidden GPS, 1 claim, no double rewards, admin-only verify, optional GPS')

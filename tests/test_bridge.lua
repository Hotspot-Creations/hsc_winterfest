-- Run locally: luatex --luaonly tests/test_bridge.lua
-- Mock only. Does not test FiveM's client/network/NUI renderer.
local root=arg[0]:match('^(.*)/tests/') or '.'
local events, commands, sent, states={}, {}, {}, {}
local names={'prompt_sandy_market','prompt_sandy_bank','cfx_prompt_sandy_mapdata'}
local function expect(ok,msg) if not ok then error(msg or 'assertion failed') end end
Config={}
dofile(root..'/bridge/prompt_sandy_config.lua')
Config.PromptSandyBridge.Activities.bank_heist={label='Bank Heist',all={'bank'}}
Config.PromptSandyBridge.Sections.bank_vault={label='Bank Vault',all={'bank'}}
Config.CelebrationExtras={
 Enabled=true,Ace='winterfest.admin',ListenForExistingCelebrationHook=true,
 Sites={
    {Id='sandy_bank',Label='Bank Fireworks',Enabled=true,Launchers={{x=1,y=2,z=3}}},
    {Id='sandy_test',Label='Test Fireworks',Enabled=true,Launchers={{x=1,y=2,z=3}}},
 },
 Sequence={{Kind='fan',Effect='starburst',Color='red',Duration=1500}},
}
states.prompt_sandy_bank='missing'
states.prompt_sandy_market='started'
states.cfx_prompt_sandy_mapdata='started'
GlobalState={}
function GetCurrentResourceName() return 'hsc_winterfest' end
function GetNumResources() return #names end
function GetResourceByFindIndex(i) return names[i+1] end
function GetResourceState(name) return states[name] or 'missing' end
function TriggerClientEvent(...) sent[#sent+1]={...} end
function TriggerEvent(...) end
function GetGameTimer() return 120000 end
function IsPlayerAceAllowed() return true end
function AddEventHandler(event,fn) events[event]=fn end
function RegisterCommand(name,fn) commands[name]=fn end
function CreateThread(fn) fn() end
function Wait() end
function SetTimeout(_,fn) fn() end
function exports(name,fn) end

dofile(root..'/bridge/prompt_sandy_server.lua')
expect(not WinterfestPromptSandy.IsMapAvailable('bank'),'Bank should be missing')
local ok,reason=WinterfestPromptSandy.IsActivityAvailable('bank_heist')
expect(not ok and reason:find('Sandy Bank'),'Bank activity should have a useful reason')
expect(not WinterfestPromptSandy.IsFireworkSiteAvailable('sandy_bank'),'Bank fireworks should be missing')
expect(WinterfestPromptSandy.IsFireworkSiteAvailable('sandy_test'),'Map-independent fireworks should remain available')
expect(WinterfestPromptSandy.IsActivityAvailable('advent'),'Ungated Advent activity should remain enabled')
expect((GlobalState.hscWinterfestMapStatus.summary.disabled or 0)==3,'Should report three disabled config entries')

-- Actual celebration extras server must filter missing bank from its ALL cue dispatch.
dofile(root..'/celebration/extras_server.lua')
sent={}
commands.wfceffects(0,{'start','all'})
local cues={}
for _,x in ipairs(sent) do
 if x[1]=='hsc_winterfest:celebration:extras:cue' then cues[#cues+1]=x[3].site end
end
expect(#cues==1 and cues[1]=='sandy_test','All show must only use map-independent test site')

states.prompt_sandy_bank='started'
WinterfestPromptSandy.Rescan()
expect(WinterfestPromptSandy.IsActivityAvailable('bank_heist'),'Bank activity should reactivate')
expect(WinterfestPromptSandy.IsFireworkSiteAvailable('sandy_bank'),'Bank fireworks should reactivate')
sent={}
commands.wfceffects(0,{'start','all'})
local foundBank=false
for _,x in ipairs(sent) do
 if x[1]=='hsc_winterfest:celebration:extras:cue' and x[3].site=='sandy_bank' then foundBank=true end
end
expect(foundBank,'Bank show must be included after starting map')

states.prompt_sandy_bank='stopped'
WinterfestPromptSandy.Rescan()
expect(not WinterfestPromptSandy.IsFireworkSiteAvailable('sandy_bank'),'Bank site must disable after stop')
print('PASS: 9 checks, bridge + dynamic firework site gating.')

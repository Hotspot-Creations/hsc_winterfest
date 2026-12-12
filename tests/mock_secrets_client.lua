-- Client journal/claim test; no FiveM server required
local ConfigNodes = {}
for _,id in ipairs({'paper','bell','postcard','claim'}) do
    ConfigNodes[#ConfigNodes+1] = {id=id,label=id..' label',detail=id..' detail',coords={x=1,y=2,z=3}}
end
Config = {Activities={Secrets={Enabled=true,Nodes=ConfigNodes}}}
local serverProgress = {step=1,done={},completed=false}
local commands,contexts={},{}
local notices={}
lib={
    callback={await=function(name, flag, module)
        assert(name=='hsc_winterfest:core:getActivity' and module=='Secrets')
        return {ok=true,progress=serverProgress}
    end},
    notify=function(args) notices[#notices+1]=args end,
    registerContext=function(args) contexts[args.id]=args end,
    showContext=function(name) assert(contexts[name]) end
}
function RegisterCommand(name,handler) commands[name]=handler end
function RegisterNetEvent() end
function CreateThread() end -- deliberately do not execute rendering loop
function AddEventHandler() end
function GetGameTimer() return 50000 end

dofile(arg[1] or 'secrets/client.lua')
assert(type(commands.wfsecretjournal)=='function','Journal command not registered')
assert(type(commands.wfsecretclaim)=='function','Claim command not registered')
commands.wfsecretjournal()
local ctx=contexts.hsc_wf_secrets_journal
assert(ctx.options[1].title=='Clues uncovered: 0/4','Fresh journal progress wrong')
assert(ctx.options[2].description:find('Sandy Shores'),'First hint missing')
commands.wfsecretclaim()
assert(not notices[#notices].description:find('Reference:'),'Reference exposed before completion')
serverProgress={step=5,completed=true,done={paper=true,bell=true,postcard=true,claim=true},claimId='HSC-WF-2026-123456'}
commands.wfsecretjournal()
ctx=contexts.hsc_wf_secrets_journal
assert(ctx.options[1].title=='Clues uncovered: 4/4','Completed journal progress wrong')
assert(ctx.options[3].title:find('HSC%-WF%-2026%-123456'),'Claim missing from journal')
commands.wfsecretclaim()
assert(notices[#notices].description:find('HSC%-WF%-2026%-123456'),'Claim reprint failed')
print('PASS: clue journal, hint and progress, no premature claim, completed reference retrieval')

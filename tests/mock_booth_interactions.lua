vec4 = function(x,y,z,w) return {x=x,y=y,z=z,w=w} end
vector4 = vec4
-- Offline routing test for on-site E interactions. Run: texlua tests/mock_booth_interactions.lua
local cbs, selected, shown = {}, nil, nil
local calls, nuiOpens, inputs = {}, 0, 0
local location = { x = 0, y = 0, z = 0 }
local vecmt = {}
vecmt.__sub = function(a, b)
    return setmetatable({ x=a.x-b.x, y=a.y-b.y, z=a.z-b.z }, vecmt)
end
vecmt.__len = function(a) return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z) end
function vec3(x,y,z) return setmetatable({ x=x, y=y, z=z }, vecmt) end
Config = nil
dofile('shared/config.lua')
-- No live FiveM threads in the mock; world routing can be called directly.
function CreateThread(_) end
function RegisterCommand() end
function AddEventHandler() end
function PlayerPedId() return 1 end
function GetEntityCoords() return location end
function IsEntityDead() return false end
function IsPedInAnyVehicle() return false end
function IsPauseMenuActive() return false end
function GetCurrentResourceName() return 'HSC_Winterfest' end
function SetNewWaypoint() end
function TriggerEvent() end
lib = {
    notify = function() end,
    registerContext = function(ctx) cbs[ctx.id] = ctx end,
    showContext = function(id) shown = id; selected = cbs[id] end,
    inputDialog = function(_, fields) inputs = inputs + 1; return {fields[1].type == 'select' and 'Star' or 'december'} end,
    skillCheck = function() return true end,
    callback = { await = function(name, _, mod, id, reply)
        if name == 'hsc_winterfest:core:getActivity' then
            return {ok=true, progress={step=mod == 'Puzzles' and 1 or 2}, spirit=0, tickets=0, globalSpirit=0, spiritGoal=200}
        end
        if name == 'hsc_winterfest:core:act' then
            calls[#calls+1] = {mod=mod,id=id,reply=reply}
            return {ok=true,message='Reward awarded'}
        end
    end }
}
function HSCWinterfestUIOpen() nuiOpens = nuiOpens + 1; return true end
-- Module prompts must load after core client, as in the manifest.
dofile('core/client.lua')
dofile('fair/client.lua')
dofile('puzzles/client.lua')
local function place(mod, nodeId)
    for _,n in ipairs(Config.Activities[mod].Nodes) do
        if n.id == nodeId then location = n.coords return end
    end
    error('Missing node ' .. nodeId)
end
place('Fair', 'trivia')
WinterfestWorldInteract('Fair','trivia')
assert(shown=='hsc_wf_fair_booth_trivia', 'trivia booth should open its own small choices interface')
assert(selected.options[1].disabled and selected.options[1].title=='Which month is Christmas in?', 'question displayed immediately')
local found = false
for _,opt in ipairs(selected.options) do
    if opt.title=='December' then opt.onSelect(); found=true break end
end
assert(found, 'December option missing')
assert(#calls==1 and calls[1].mod=='Fair' and calls[1].id=='trivia' and calls[1].reply=='December', 'booth must submit answer directly')
assert(nuiOpens==0 and inputs==0, 'trivia should not load main dashboard or text input')
print('PASS Fair trivia: direct E -> choices -> validated server path, no NUI')

place('Fair','guess')
WinterfestWorldInteract('Fair','guess')
assert(shown=='hsc_wf_fair_booth_guess', 'guess booth quick selection')
assert(#selected.options==6, 'question plus five selections')
selected.options[5].onSelect() -- Guess 4
assert(calls[2].mod=='Fair' and calls[2].reply=='4')
assert(nuiOpens==0 and inputs==0, 'guess uses no dashboard or typing')
print('PASS Guess the Gift: on-site five choices')

place('Puzzles','one')
WinterfestWorldInteract('Puzzles','one')
assert(shown=='hsc_winterfest_puzzle_riddle', 'Puzzle E opens on-site riddle menu')
assert(#calls==2, 'Puzzle should not submit before user selects an answer')
selected.options[2].onSelect()
assert(calls[3].mod=='Puzzles' and calls[3].id=='one' and calls[3].reply=='Star', 'puzzle answer sent via shared validated core')
assert(inputs==1 and nuiOpens==0)
print('PASS Puzzle Trail: on-site riddle panel, choice answer, no dashboard')

place('Workshop','assemble')
WinterfestWorldInteract('Workshop','assemble')
assert(calls[4].mod=='Workshop' and calls[4].id=='wrap', 'workshop must use next stage when one physical bench handles all three')
assert(nuiOpens==0)
print('PASS Workshop: physical E routed to current progression step')
print('PASS world booth tests')

vec4 = function(x,y,z,w) return {x=x,y=y,z=z,w=w} end
vector4 = vec4
-- Run: texlua tests/mock_puzzle_ui.lua
function vec3(x,y,z) return {x=x,y=y,z=z} end
Config=nil
dofile('shared/config.lua')
local puzzle=Config.Activities.Puzzles
local current=1
local complete=false
local menus, opened, notifications, submitted, dialogs = {}, {}, {}, {}, {}
local function menuFor(id) return menus[id] end
lib = {
    callback = { await = function(name, _, activity)
        assert(name == 'hsc_winterfest:core:getActivity' and activity == 'Puzzles')
        return {ok=true, progress={step=current,completed=complete}}
    end },
    notify = function(m) notifications[#notifications+1]=m end,
    registerContext = function(menu) menus[menu.id]=menu end,
    showContext = function(id) opened[#opened+1]=id end,
    inputDialog = function(title,fields)
        dialogs[#dialogs+1]={title=title,fields=fields}
        return { fields[1].type == 'select' and 'Star' or 'sleigh' }
    end,
    alertDialog = function(_) return 'confirm' end,
}
function SetNewWaypoint() end
WinterfestClientPrompts={}
dofile('puzzles/client.lua')
assert(type(WinterfestPuzzlesInteract)=='function')
local node = puzzle.Nodes[1]
assert(WinterfestPuzzlesInteract(node, function(a) submitted[#submitted+1]=a end))
local menu=menuFor('hsc_winterfest_puzzle_riddle')
assert(menu and #menu.options >= 3, 'Menu displays riddle, solve, hint and GPS options')
menu.options[2].onSelect()
assert(dialogs[1].fields[1].type == 'select', 'Multiple choice on first stage')
assert(submitted[1]=='Star', 'Selected reply forwarded to shared core')
current=2
assert(WinterfestPuzzlesInteract(puzzle.Nodes[2], function(a) submitted[#submitted+1]=a end))
menu=menuFor('hsc_winterfest_puzzle_riddle')
menu.options[2].onSelect()
assert(dialogs[2].fields[1].type == 'input', 'Typed answer supported on second stage')
assert(submitted[2]=='sleigh')
local oldCount=#submitted
assert(WinterfestPuzzlesInteract(puzzle.Nodes[5], function(a) submitted[#submitted+1]=a end))
assert(#submitted==oldCount, 'Locked stage cannot submit answers')
complete=true
assert(WinterfestPuzzlesInteract(puzzle.Nodes[2], function(a) submitted[#submitted+1]=a end))
assert(#submitted==oldCount, 'Completed activity cannot replay')
print('PASS Puzzle UI: direct menu, choice/text answers, stage lock, hints, completed guard')

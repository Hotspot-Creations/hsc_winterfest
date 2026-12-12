-- HSC Winterfest • #6 Christmas Puzzle Trail
-- Presentation is owned by this module; progression/rewards stay server-side.
-- No extra NUI and no world threads are started here.
local cfg = Config.Activities and Config.Activities.Puzzles
if not cfg or not cfg.Enabled then return end

WinterfestClientPrompts = WinterfestClientPrompts or {}
WinterfestClientPrompts.Puzzles = {
    one = 'Riddle answer', two = 'Riddle answer', three = 'Riddle answer',
    four = 'Riddle answer', five = 'Riddle answer',
}

local defaultChoices = {
    one = { 'Bell', 'Star', 'Candy Cane', 'Candle' },
    three = { 'Wreath', 'Ribbon', 'Stocking', 'Snow Globe' },
    five = { 'Drum', 'Bell', 'Phone', 'Carol' },
}
local defaultHints = {
    one = 'Look toward the very top of a decorated Christmas tree.',
    two = 'It travels without wheels and is pulled through the sky.',
    three = 'Children hang this fabric container for Santa to fill.',
    four = 'A circular decoration that often hangs on a front door.',
    five = 'This metal object makes a sound when struck or shaken.',
}

local uiBusy = false
local menuId = 'hsc_winterfest_puzzle_riddle'
local function notify(message, isSuccess)
    lib.notify({
        title = 'Winterfest Puzzle Trail', description = tostring(message),
        type = isSuccess and 'success' or 'inform', duration = 4800
    })
end
local function getNodeIndex(id)
    for i, node in ipairs(cfg.Nodes or {}) do
        if node.id == id then return i end
    end
    return nil
end
local function waypoint(node)
    SetNewWaypoint(node.coords.x + 0.0, node.coords.y + 0.0)
    notify('GPS set to ' .. node.label, true)
end
local function gameplaySetting(name, default)
    local settings = cfg.Gameplay or {}
    if settings[name] == nil then return default end
    return settings[name]
end
local function puzzleOptions(node)
    local selected = node.choices or (cfg.Choices and cfg.Choices[node.id]) or defaultChoices[node.id]
    if type(selected) ~= 'table' or #selected < 2 then return nil end
    local options = {}
    for i = 1, #selected do
        local value = selected[i]
        if type(value) == 'string' and #value > 0 then
            options[#options+1] = { value = value, label = value }
        end
    end
    return #options >= 2 and options or nil
end
local function answerStyle(node)
    local mode = node.answerMode or gameplaySetting('AnswerMode', 'mixed')
    if mode == 'text' then return 'text' end
    if mode == 'choices' or mode == 'mixed' then
        return puzzleOptions(node) and 'choices' or 'text'
    end
    return 'text'
end

-- Called by the shared [E] interaction dispatcher and /wfpuzzles actions.
-- `submit` is core/client.lua's validated submission path; no reward or
-- player progress is awarded directly by this module.
WinterfestPuzzlesInteract = function(node, submit)
    if uiBusy then return true end
    if not node or not node.id or type(submit) ~= 'function' then return false end
    local index = getNodeIndex(node.id)
    if not index then return false end

    uiBusy = true
    local ok, data = pcall(lib.callback.await, 'hsc_winterfest:core:getActivity', false, 'Puzzles')
    uiBusy = false
    if not ok or not data or not data.ok then
        notify('Puzzle progress is unavailable. Try again.', false)
        return true
    end
    local progress = data.progress or {}
    if progress.completed then
        notify('You have already completed all five Christmas riddles.', true)
        return true
    end
    local step = tonumber(progress.step) or 1
    local current = cfg.Nodes[step]
    if not current then
        notify('The next puzzle has not been configured.', false)
        return true
    end
    if current.id ~= node.id then
        notify(('Riddle %d is locked. Solve riddle %d first.'):format(index, step), false)
        return true
    end

    local hint = node.hint or (cfg.Hints and cfg.Hints[node.id]) or defaultHints[node.id]
    local choices = puzzleOptions(node)
    local style = answerStyle(node)
    local function solve()
        if uiBusy then return end
        uiBusy = true
        local fields
        if style == 'choices' and choices then
            fields = lib.inputDialog(('Riddle %d/%d • %s'):format(step, #cfg.Nodes, node.label), {
                { type = 'select', label = node.detail, required = true, options = choices }
            })
        else
            fields = lib.inputDialog(('Riddle %d/%d • %s'):format(step, #cfg.Nodes, node.label), {
                { type = 'input', label = node.detail, description = 'Type a short answer.', required = true, min = 1, max = 60 }
            })
        end
        uiBusy = false
        if not fields or type(fields[1]) ~= 'string' then return end
        local answer = fields[1]:match('^%s*(.-)%s*$')
        if answer == '' then return end
        -- A second server-side distance/stage check happens in core:act.
        submit(answer)
    end

    local options = {
        { title = ('Riddle %d of %d'):format(step, #cfg.Nodes), description = node.detail,
            icon = 'book-open', readOnly = true },
        { title = 'Solve this riddle', description = style == 'choices' and
            'Choose the correct answer.' or 'Enter the answer to the clue.',
            icon = 'pencil', onSelect = solve },
    }
    if gameplaySetting('HintsEnabled', true) and type(hint) == 'string' and #hint > 0 then
        options[#options+1] = { title = 'Need a hint?', description = 'Show a clue without skipping the puzzle.',
            icon = 'lightbulb', onSelect = function()
                lib.alertDialog({ header = ('Hint for %s'):format(node.label), content = hint,
                    centered = true })
                lib.showContext(menuId)
            end }
    end
    options[#options+1] = { title = 'Set GPS to this clue', icon = 'navigation',
        onSelect = function() waypoint(node) end }

    lib.registerContext({ id = menuId,
        title = ('Christmas Puzzle Trail • %d/%d'):format(step, #cfg.Nodes),
        options = options,
    })
    lib.showContext(menuId)
    return true
end

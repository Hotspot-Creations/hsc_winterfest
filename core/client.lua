-- HSC Winterfest • universal activity client. No NUI, camera fades or SetNuiFocus.
-- Activity folders register their own prompts; core only renders and routes.
WinterfestClientPrompts = {}
local INPUTS = WinterfestClientPrompts
local opened = false
local activePrompt = nil
local pending = false
local raceTarget = nil
local function alert(msg, ok)
    lib.notify({ title = 'HSC Winterfest', description = tostring(msg or 'Unknown result.'),
        type = ok and 'success' or 'error', duration = 5200 })
end
local function waypoint(coords, label)
    if not coords then return end
    SetNewWaypoint(coords.x + 0.0, coords.y + 0.0)
    lib.notify({ title = 'Winterfest Route', description = 'GPS set: ' .. (label or 'Objective'), type = 'inform' })
end
-- Gracefully handle a missing activity Nodes array; report it during startup.
local function nodesFor(cfg)
    if type(cfg) == 'table' and type(cfg.Nodes) == 'table' then return cfg.Nodes end
    return {}
end
local function get(name)
    local data = lib.callback.await('hsc_winterfest:core:getActivity', false, name)
    if not data or not data.ok then alert(data and data.message or 'Cannot reach Winterfest server.', false) return nil end
    return data
end
local function getCurrent(cfg, progress)
    local kind = cfg.Type
    local nodes = nodesFor(cfg)
    if kind == 'story' or kind == 'workshop' then
        return nodes[progress.step or 1]
    elseif kind == 'delivery' then
        if progress.active then
            for _, node in ipairs(nodes) do if node.id == progress.active then return node end end
        end
        return nodes[1]
    elseif kind == 'rescue' then
        if progress.phase == 'find' and progress.active then
            for _, node in ipairs(nodes) do if node.id == progress.active then return node end end
        end
        return nodes[1]
    elseif kind == 'race' then
        return progress.racing and nodes[progress.raceNext or 2] or nodes[1]
    elseif kind == 'celebration' then return nodes[1] end
    return nil
end
local openActivity
local function perform(name, node, suppliedReply)
    if pending then return end
    local cfg = Config.Activities[name]
    if not cfg or not cfg.Enabled then return end
    local ped = PlayerPedId()
    -- Snowball Toss has been retired; stale Fair nodes in custom configs are ignored.
    if name == 'Fair' and node.game == 'snowball' then return end
    if name == 'Fair' and node.game == 'wheel' and
        (not cfg.Wheel or cfg.Wheel.Enabled ~= false) then
        TriggerEvent('hsc_winterfest:fair:wheel:requestSpin')
        return
    end
    local raceSettings = name == 'Racing' and (cfg.Race or {}) or nil
    local allowedDistance = raceSettings and math.min(30.0, math.max(4.0, tonumber(raceSettings.CheckpointRadius) or 14.0))
        or (Config.ActivityServerDistance or 6.0)
    if #(GetEntityCoords(ped) - node.coords) > allowedDistance then
        return alert('Too far away. Use GPS, then interact at the location.', false)
    end
    if IsEntityDead(ped) then return alert('You cannot participate while incapacitated.', false) end

    -- Puzzle presentation belongs to puzzles/client.lua. The activity core
    -- retains the sole trusted path for submitting the response to the server.
    -- A blank NUI answer opens the same on-site riddle interface as [E].
    if name == 'Puzzles' and (suppliedReply == nil or suppliedReply == '') and WinterfestPuzzlesInteract then
        return WinterfestPuzzlesInteract(node, function(answer)
            perform(name, node, answer)
        end)
    end

    local reply = suppliedReply or ''
    -- Reindeer owns the on-site calming sequence. The server only accepts
    -- the completion action after the client finishes that sequence.
    if name == 'Reindeer' and (suppliedReply == nil or suppliedReply == '') and WinterfestReindeerInteract then
        return WinterfestReindeerInteract(node, function()
            perform(name, node, 'rescued')
        end)
    end
    -- Rescue gameplay lives in rescues/client.lua. The core still handles the
    -- server-authoritative action, GPS, rewards and NUI entry point.
    if name == 'Rescues' then
        if type(WinterfestRescuePrepare) ~= 'function' then
            return alert('Rescue module is not loaded. Check rescues/client.lua.', false)
        end
        local proceed, preparedReply = WinterfestRescuePrepare(node)
        if not proceed then return end
        reply = preparedReply or ''
    end
    if name == 'Deliveries' and node.id == 'pickup' and reply == '' then
        local batch = cfg.BatchDelivery or {}
        if batch.Enabled ~= false then
            local fields = lib.inputDialog('Santa Delivery Dispatch', {
                { type = 'select', label = 'Pick up parcels', required = true, default = 'all',
                  options = { { value = 'all', label = 'Load all remaining parcels (one trip)' },
                              { value = 'single', label = 'One parcel at a time' } } }
            })
            if not fields then return end
            reply = fields[1]
        else
            reply = 'single'
        end
    end
    if name == 'Racing' and not IsPedInAnyVehicle(ped, false) then
        return alert('Holiday Racing requires a vehicle.', false)
    end
    if suppliedReply == nil and name == 'Fair' and node.game == 'wheel' then
        local accepted = lib.alertDialog({ header = node.label, content = node.detail, centered = true, cancel = true })
        if accepted ~= 'confirm' then return end
        reply = 'spin'
    elseif suppliedReply == nil and INPUTS[name] and INPUTS[name][node.id] then
        local fields = lib.inputDialog(node.label, {{ type = 'input', label = INPUTS[name][node.id], required = true, min = 1, max = 100 }})
        if not fields then return end
        reply = tostring(fields[1] or '')
    end
    pending = true
    if name == 'Photos' then
        if type(WinterfestPhotoCapture) ~= 'function' then
            pending = false
            return alert('Photo camera script not loaded. Add photos/client.lua to fxmanifest.lua.', false)
        end
        local shotTaken, token = WinterfestPhotoCapture(node)
        if not shotTaken then pending = false return end
        reply = token -- Unique server-issued session for this specific photo spot.
    elseif name == 'Workshop' then
        local ok = lib.skillCheck({ 'easy', 'medium', 'easy' }, { 'w', 'a', 's', 'd' })
        if not ok then pending = false return alert('The workshop step failed. Try again.', false) end
    elseif name == 'Santa' and node.id == 'rescue' then
        local ok = lib.progressCircle({ duration = 5500, label = 'Rescuing Santa and securing the gifts...',
            canCancel = true, disable = { move = true, car = true, combat = true } })
        if not ok then pending = false return end
    elseif name == 'Heist' and node.id == 'lock' then
        local ok = lib.skillCheck({ 'easy', 'medium' }, { 'w', 'a', 's', 'd' })
        if not ok then pending = false return alert('The cargo lock resisted. Try again.', false) end
    end
    local response = lib.callback.await('hsc_winterfest:core:act', false, name, node.id, reply)
    pending = false
    if not response then return alert('The server did not respond.', false) end
    -- Inform the local escort scene after the authoritative server response.
    if name == 'Rescues' then
        TriggerEvent('hsc_winterfest:rescues:result', node.id, response)
    end
    -- Racing owns its route/HUD. Always forward validated server results to it.
    if name == 'Racing' then
        TriggerEvent('hsc_winterfest:racing:result', response, node.id)
    end
    alert(response.message, response.ok)
    if response.ok then
        if name == 'Racing' then
            raceTarget = nil
            if response.waypoint then
                for _, candidate in ipairs(nodesFor(cfg)) do
                    if math.abs(candidate.coords.x - response.waypoint.x) < 0.5 and
                        math.abs(candidate.coords.y - response.waypoint.y) < 0.5 then
                        raceTarget = candidate break
                    end
                end
            end
        end
        -- Players choose GPS explicitly. Race guidance belongs to the active race.
        if name == 'Scavenger' then
            TriggerEvent('hsc_winterfest:scavenger:collected', node.id)
        elseif name == 'Reindeer' then
            TriggerEvent('hsc_winterfest:reindeer:found', node.id)
        end
        if name == 'Deliveries' and node.id == 'pickup' then
            TriggerEvent('hsc_winterfest:deliveries:parcelCollected')
        end
        if response.effect == 'secret' then
            lib.alertDialog({ header = 'Hidden Hotspot Creations Gift',
                content = response.message .. '\n\nOpen a ticket in the Hotspot Creations Discord and provide your claim reference. No discount code is distributed inside the game.', centered = true })
        end
        if response.effect == 'fireworks' or response.effect == 'finish' then
            TriggerEvent('hsc_winterfest:core:localFireworks')
        elseif response.effect == 'lights' then
            TriggerEvent('hsc_winterfest:core:lightGlow', node.coords)
            PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        end
    end
end
local function findNode(cfg, id)
    for _, node in ipairs(nodesFor(cfg)) do if node.id == id then return node end end
end
openActivity = function(name, requestedId)
    if Config.Activities[name] and Config.Activities[name].Hidden then
        return alert('Explore the festival to discover clues in person.', false)
    end
    -- Multiple courses belong to Racing, not the generic single-node activity menu.
    if name == 'Racing' and WinterfestRacingOpenMenu then return WinterfestRacingOpenMenu() end
    if Config.UI and Config.UI.Enabled and HSCWinterfestUIOpen and HSCWinterfestUIOpen('activity', name) then
        return
    end
    local cfg = Config.Activities[name]
    if not cfg or not cfg.Enabled then return alert('Activity disabled.', false) end
    local state = get(name)
    if not state then return end
    local m = state.progress
    local current = getCurrent(cfg, m)
    if name == 'Racing' then raceTarget = m.racing and current or nil end
    if requestedId and not current then current = findNode(cfg, requestedId) end
    local options = {
        { title = ('Spirit: %s | Tickets: %s | Community: %s/%s'):format(state.spirit, state.tickets,
            state.globalSpirit, state.spiritGoal), disabled = true, icon = 'star' },
        { title = cfg.Description, disabled = true, icon = 'info' }
    }
    if m.completed and cfg.Type ~= 'fair' and cfg.Type ~= 'workshop' and cfg.Type ~= 'race' then
        options[#options+1] = { title = 'Activity completed', icon = 'check', disabled = true }
    elseif current then
        local objective = current
        options[#options+1] = { title = 'Current objective: ' .. objective.label, description = objective.detail,
            icon = 'map-pin', onSelect = function() perform(name, objective) end }
        options[#options+1] = { title = 'Set GPS to objective', icon = 'navigation',
            onSelect = function()
                if name == 'Racing' then TriggerEvent('hsc_winterfest:racing:navigate')
                else waypoint(objective.coords, objective.label) end
            end }
    end
    if name == 'Deliveries' and m.mode == 'all' and type(m.loaded) == 'table' then
        local count = 0
        for _, destination in ipairs(nodesFor(cfg)) do
            if m.loaded[destination.id] and not m.done[destination.id] then
                count = count + 1
                local target = destination
                options[#options+1] = { title = 'Loaded parcel: ' .. target.label,
                    description = 'Deliver in any order. ' .. (target.detail or ''), icon = 'truck',
                    onSelect = function() perform(name, target) end }
            end
        end
        options[#options+1] = { title = ('Parcels remaining in van: %d'):format(count),
            icon = 'box', disabled = true }
    end
    if cfg.Type == 'collect' then
        for _, node in ipairs(nodesFor(cfg)) do
            local target = node
            local done = m.done[target.id]
            options[#options + 1] = {
                title = (done and '✓ ' or '') .. target.label,
                description = done and 'Discovered' or target.detail,
                icon = done and 'check' or 'gift',
                disabled = done,
                onSelect = function() perform(name, target) end
            }
        end
    elseif cfg.Type == 'fair' then
        for _, node in ipairs(nodesFor(cfg)) do
            if node.game ~= 'snowball' then
                local target = node
                options[#options+1] = { title = target.label, description = target.detail, icon = 'ticket',
                    onSelect = function() perform(name, target) end }
            end
        end
        options[#options+1] = { title = ('Plays today: %s/%s'):format(m.attemptsToday, cfg.MaxPlaysPerDay), disabled = true }
    elseif cfg.Type == 'workshop' then
        options[#options+1] = { title = ('Toys completed today: %s/%s'):format(m.cycles, cfg.MaxToysPerDay), disabled = true }
    elseif cfg.Type == 'race' then
        options[#options+1] = { title = ('Personal best: %s'):format(m.best and (m.best .. ' seconds') or 'Not set'), disabled = true }
    end
    if cfg.Hidden then
        options[#options+1] = { title = 'A hidden HSC gift awaits patient explorers.', disabled = true }
    end
    lib.registerContext({ id = 'hsc_wf_module_' .. name:lower(), title = cfg.Title, menu = 'hsc_winterfest_main', options = options })
    lib.showContext('hsc_wf_module_' .. name:lower())
end

local function wfAutoEnabled(key)
    return not (Config.Diagnostics and Config.Diagnostics.Enabled and Config.Diagnostics[key] == false)
end

-- One generic interaction thread instead of many competing ox_lib text UIs.
local locations = {}
for name, cfg in pairs(Config.Activities) do
    if type(cfg) == 'table' and cfg.Enabled and name ~= 'Scavenger' and name ~= 'Reindeer' and name ~= 'Racing' then
        if type(cfg.Nodes) ~= 'table' then
            print(('[HSC Winterfest Config] Missing Nodes table: Config.Activities.%s.Nodes. World interaction skipped for this activity.'):format(tostring(name)))
        end
        -- Scavenger/Reindeer/Racing own their world prompts. Avoid duplicate [E] handlers.
        for _, node in ipairs(nodesFor(cfg)) do
            -- For workshop, all substeps are at the same physical station.
            if not (name == 'Workshop' and node.id ~= 'assemble') and
                not (name == 'Fair' and node.game == 'snowball') and
                not (name == 'Fair' and node.game == 'wheel' and (not cfg.Wheel or cfg.Wheel.Enabled ~= false)) then
                locations[#locations+1] = { name = name, node = node, coords = node.coords }
            end
        end
    end
end
if wfAutoEnabled('WorldPrompts') then
CreateThread(function()
    while true do
        local ped = PlayerPedId()
        local coords = GetEntityCoords(ped)
        local nearest, distance = nil, 999999.0
        for _, entry in ipairs(locations) do
            local d = #(entry.coords - coords)
            if d < distance then nearest, distance = entry, d end
        end
        if nearest and distance <= 22.0 then
            local node = nearest.node
            if distance > 4.0 and nearest.name ~= 'Secrets' then
                DrawMarker(2, node.coords.x, node.coords.y, node.coords.z + 0.75,
                    0.0,0.0,0.0, 0.0,0.0,0.0, 0.3,0.3,0.3, 255,107,69,170,
                    false,true,2,false,nil,nil,false)
            end
            if distance < (Config.ActivityInteractDistance or 2.8) and
                not (WinterfestPhotoActive and WinterfestPhotoActive()) then
                local prompt = ('[E] %s'):format(nearest.name == 'Secrets' and 'Inspect unusual object' or node.label)
                if activePrompt ~= prompt then
                    if activePrompt then lib.hideTextUI() end
                    lib.showTextUI(prompt)
                    activePrompt = prompt
                end
                if IsControlJustReleased(0, 38) and not pending then
                    -- Hide the world prompt while a booth-specific dialog runs.
                    if activePrompt then lib.hideTextUI() activePrompt = nil end
                    -- World booths trigger their activity directly. /winterfest remains
                    -- the optional overview/Passport, not a mandatory extra step.
                    WinterfestWorldInteract(nearest.name, nearest.node.id)
                end
            elseif activePrompt then
                lib.hideTextUI()
                activePrompt = nil
            end
            Wait(0)
        else
            if activePrompt then lib.hideTextUI() activePrompt = nil end
            Wait(650)
        end
    end
end)
end

RegisterCommand(Config.PassportCommand or 'wfpassport', function()
    if Config.UI and Config.UI.Enabled and HSCWinterfestUIOpen and HSCWinterfestUIOpen('passport') then
        return
    end
    local data = lib.callback.await('hsc_winterfest:core:getPassport', false)
    if not data or not data.ok then return alert(data and data.message or 'Passport unavailable.', false) end
    local options = {
        { title = ('Your spirit: %s | Advent-shop tickets: %s'):format(data.spirit, data.tickets), icon = 'star', disabled = true },
        { title = ('Community spirit: %s / %s'):format(data.globalSpirit, data.spiritGoal),
            progress = math.min(100, math.floor(100 * data.globalSpirit / math.max(1, data.spiritGoal))),
            icon = 'heart', disabled = true }
    }
    for name, cfg in pairs(Config.Activities) do
        if cfg.Enabled and not cfg.Hidden then
            local progress = data.modules[name] or {}
            local done = 0
            for _, claimed in pairs(progress.done or {}) do if claimed then done = done+1 end end
            local desc = cfg.Type == 'workshop' and ('Toys today: ' .. (progress.cycles or 0)) or
                cfg.Type == 'fair' and ('Fair games today: ' .. (progress.attemptsToday or 0)) or
                ('Progress: ' .. done .. '/' .. (#nodesFor(cfg)))
            options[#options+1] = { title = ('#%02d %s'):format(cfg.Number, cfg.Title), description = desc,
                icon = progress.completed and 'check' or 'gift',
                onSelect = function() openActivity(name) end }
        end
    end
    table.sort(options, function(a,b)
        local an, bn = tonumber((a.title or ''):match('^#(%d+)')), tonumber((b.title or ''):match('^#(%d+)'))
        if an and bn then return an < bn end
        return not an and bn ~= nil
    end)
    lib.registerContext({ id = 'hsc_wf_passport', title = 'HSC Winterfest Passport', options = options })
    lib.showContext('hsc_wf_passport')
end, false)


-- Shared world interaction dispatcher. Activity-specific booth interfaces stay
-- in their module folders; core only routes the local E interaction.
WinterfestWorldInteract = function(name, nodeId)
    if pending then return end
    local cfg = Config.Activities and Config.Activities[name]
    if not cfg or not cfg.Enabled then return end
    local node = findNode(cfg, nodeId)
    if not node or (name == 'Fair' and node.game == 'snowball') then return end

    -- Fair owns its own question/answer UI (no global Christmas dashboard).
    if name == 'Fair' and WinterfestFairInteract then
        local handled = WinterfestFairInteract(node, function(reply)
            perform(name, node, reply)
        end)
        if handled then return end
    end

    -- Workshop has one physical bench for three sequential gameplay stages.
    -- Interact with the correct next stage, not always the assemble node.
    if name == 'Workshop' then
        local data = get(name)
        if not data then return end
        local step = math.max(1, math.min(#nodesFor(cfg), tonumber(data.progress.step) or 1))
        node = nodesFor(cfg)[step]
    end
    perform(name, node)
end

-- Used by the NUI as well as original ox_lib activity menus. Never accepts
-- coordinates from browser JS: only server-configured activity nodes.
WinterfestGetInputPrompt = function(name, nodeId)
    return INPUTS[name] and INPUTS[name][nodeId] or nil
end
WinterfestPerformActivity = function(name, nodeId, reply)
    local cfg = Config.Activities[name]
    if not cfg or not cfg.Enabled then return end
    local node = findNode(cfg, nodeId)
    if node then perform(name, node, reply) end
end

-- Called by the hub even if shortcut commands are disabled.
WinterfestOpenActivity = openActivity

if Config.ModuleCommands then
    for name, cfg in pairs(Config.Activities) do
        if cfg.Enabled then
            local module = name
            RegisterCommand('wf' .. name:lower(), function() openActivity(module) end, false)
        end
    end
end

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and activePrompt then lib.hideTextUI() end
end)


WinterfestGetRaceTarget = function() return raceTarget end
-- Used by #11 racing to restore target state after reconnecting.
WinterfestRacingSetTarget = function(node) raceTarget = node end
WinterfestIsActionPending = function() return pending end

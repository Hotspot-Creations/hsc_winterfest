-- HSC Winterfest • universal server-side activity engine, v0.6.0
-- Never trust client progress, answers, coordinates, timestamps or reward values.
Winterfest = { modules = {}, processors = {} }
local W = Winterfest
local season = tostring(Config.Season or '2026')
math.randomseed(os.time())
local globalKey = 'wf:global:' .. season
local activityBusy, lastRequest = {}, {}
local function load(key)
    local raw = GetResourceKvpString(key)
    if not raw then return {} end
    local ok, parsed = pcall(json.decode, raw)
    return (ok and type(parsed) == 'table') and parsed or {}
end
local function save(key, value) SetResourceKvp(key, json.encode(value)) end
local global = load(globalKey)
global.spirit = math.max(0, math.floor(tonumber(global.spirit) or 0))
global.claims = type(global.claims) == 'table' and global.claims or {}
global.celebration = type(global.celebration) == 'table' and global.celebration or { active = false }
local function playerKey(src)
    local license = WinterfestBridge.GetPersistentId(src)
    return license and ('wf:player:' .. season .. ':' .. license) or nil, license
end
local function playerLoad(src)
    local key, license = playerKey(src)
    if not key then return nil end
    local state = load(key)
    state.modules = type(state.modules) == 'table' and state.modules or {}
    state.spirit = math.max(0, math.floor(tonumber(state.spirit) or 0))
    return key, license, state
end
local function moduleState(state, name)
    local m = state.modules[name]
    if type(m) ~= 'table' then m = {} state.modules[name] = m end
    m.done = type(m.done) == 'table' and m.done or {}
    m.step = tonumber(m.step) or 1
    return m
end
local function nodeById(cfg, id)
    for i, node in ipairs(cfg.Nodes or {}) do
        if node.id == id then return node, i end
    end
    return nil
end
local function nearby(src, coords, moduleName)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local here = GetEntityCoords(ped)
    if not here then return false end
    local radius = Config.ActivityServerDistance or 6.0
    if moduleName == 'Racing' then
        local racing = Config.Activities and Config.Activities.Racing
        local race = racing and racing.Race or {}
        radius = math.min(30.0, math.max(4.0, tonumber(race.CheckpointRadius) or 14.0))
    end
    return #(here - coords) <= radius
end
local function fail(msg) return { ok = false, message = msg } end
local function copyPublic(m)
    return {
        step = m.step or 1, done = m.done or {}, active = m.active,
        phase = m.phase, started = m.started, checkpoint = m.checkpoint, racing = type(m.run) == 'table', raceNext = m.run and m.run.step,
        mode = m.mode, loaded = m.loaded or {},
        completed = m.completed == true, cycles = m.cycles or 0,
        best = m.best, attemptsToday = m.attemptsToday or 0,
        claimId = m.claimId,
    }
end
local function award(state, amount)
    amount = math.max(0, math.min(1000, math.floor(tonumber(amount) or 0)))
    state.spirit = state.spirit + amount
    global.spirit = global.spirit + amount
    save(globalKey, global)
    return amount
end
local function awardResult(state, cfg, amount, msg, effect)
    local points = award(state, amount)
    return { ok = true, message = msg .. (' (+%s spirit)'):format(points),
        added = points, spirit = state.spirit, effect = effect }
end
function W.Register(name, kind, processor)
    local cfg = Config.Activities[name]
    assert(cfg and cfg.Type == kind, ('Missing Winterfest module: %s'):format(name))
    assert(type(processor) == 'function', ('Winterfest module %s has no processor'):format(name))
    if cfg.Enabled then
        W.modules[name] = kind
        W.processors[name] = processor
    end
end
local function answerCorrect(moduleName, id, input)
    local expected = WinterfestAnswers[moduleName] and WinterfestAnswers[moduleName][id]
    if not expected then return true end
    if type(input) ~= 'string' or #input > 100 then return false end
    return input:lower():match('^%s*(.-)%s*$') == expected
end
local function completion(m, cfg)
    if (m.step or 1) > #cfg.Nodes then m.completed = true end
end
local function completedCount(m)
    local count = 0
    for _, value in pairs(m.done) do if value then count = count + 1 end end
    return count
end
local function findNext(cfg, m, first)
    for i = first, #cfg.Nodes do
        if not m.done[cfg.Nodes[i].id] then return cfg.Nodes[i] end
    end
    return nil
end

-- Generic server primitives only. Activity handlers live in their own folders.
W.Util = {
    Fail = fail, Award = award, AwardResult = awardResult,
    AnswerCorrect = answerCorrect, Completion = completion,
    CompletedCount = completedCount, FindNext = findNext,
    NodeById = nodeById, PlayerKey = playerKey, PlayerLoad = playerLoad,
    ModuleState = moduleState, Save = save, Global = global,
    SaveGlobal = function() save(globalKey, global) end, Season = season,
}

local function getPublicState(src, moduleName)
    local cfg = Config.Activities[moduleName]
    if not cfg or not cfg.Enabled or not W.modules[moduleName] then return fail('This activity is disabled.') end
    if WinterfestPromptSandy then
        local available, reason = WinterfestPromptSandy.IsActivityAvailable(moduleName)
        if not available then return fail(reason) end
    end
    local _, _, state = playerLoad(src)
    if not state then return fail('Rockstar license identifier is required.') end
    local m = moduleState(state, moduleName)
    return { ok = true, activity = moduleName, progress = copyPublic(m),
        spirit = state.spirit, tickets = WinterfestAdvent and WinterfestAdvent.GetTickets(src) or 0,
        globalSpirit = global.spirit, spiritGoal = Config.SpiritGoal,
        celebration = global.celebration.active, rewardClaimed = m.claimId }
end
lib.callback.register('hsc_winterfest:core:getActivity', function(src, moduleName)
    if type(moduleName) ~= 'string' or #moduleName > 32 then return fail('Invalid activity.') end
    return getPublicState(src, moduleName)
end)
lib.callback.register('hsc_winterfest:core:getPassport', function(src)
    local _, _, state = playerLoad(src)
    if not state then return fail('Rockstar license identifier is required.') end
    local public = {}
    for name, kind in pairs(W.modules) do public[name] = copyPublic(moduleState(state, name)) end
    return { ok = true, modules = public, spirit = state.spirit,
        tickets = WinterfestAdvent and WinterfestAdvent.GetTickets(src) or 0,
        globalSpirit = global.spirit,
        spiritGoal = Config.SpiritGoal, celebration = global.celebration.active }
end)
lib.callback.register('hsc_winterfest:core:act', function(src, moduleName, nodeId, reply)
    if type(moduleName) ~= 'string' or type(nodeId) ~= 'string' or
        #moduleName > 32 or #nodeId > 40 then return fail('Invalid request.') end
    local cfg = Config.Activities[moduleName]
    local kind = W.modules[moduleName]
    if not cfg or not cfg.Enabled or not kind then return fail('Activity is unavailable.') end
    if WinterfestPromptSandy then
        local available, reason = WinterfestPromptSandy.IsActivityAvailable(moduleName)
        if not available then return fail(reason) end
    end
    local node, idx = nodeById(cfg, nodeId)
    if not node then return fail('Unknown activity location.') end
    if activityBusy[src] then return fail('A previous activity action is processing.') end
    if lastRequest[src] and os.time() - lastRequest[src] < (Config.ActivityActionCooldown or 2) then
        return fail('Please wait a moment before trying again.')
    end
    if not nearby(src, node.coords, moduleName) then return fail('Move closer to the activity location.') end
    activityBusy[src] = true
    lastRequest[src] = os.time()
    local ok, response = pcall(function()
        local key, _, state = playerLoad(src)
        if not key then return fail('Missing Rockstar license identifier.') end
        local m = moduleState(state, moduleName)
        local processor = W.processors[moduleName]
        if not processor then return fail('Activity processor unavailable.') end
        local result = processor(src, moduleName, cfg, m, state, node, idx, reply)
        if result and result.ok then
            save(key, state)
            if (result.added or 0) > 0 and WinterfestAdvent and Config.Advent.Enabled then
                local rate = math.max(1, tonumber(Config.SpiritTicketsPer) or 10)
                local tickets = math.floor(result.added / rate)
                if tickets > 0 and WinterfestAdvent.AddTickets(src, tickets) then
                    result.ticketsEarned = tickets
                    result.message = result.message .. (' (+%s Winterfest tickets)'):format(tickets)
                end
            end
        end
        return result
    end)
    activityBusy[src] = nil
    if not ok then
        print(('[HSC Winterfest] Activity %s failed: %s'):format(moduleName, tostring(response)))
        return fail('The activity could not be completed. Please report this to staff.')
    end
    return response or fail('No activity result.')
end)

exports('GetWinterfestSpirit', function(src)
    local _, _, state = playerLoad(src)
    return state and state.spirit or 0
end)
exports('GetWinterfestGlobalSpirit', function() return global.spirit end)

AddEventHandler('playerDropped', function() activityBusy[source], lastRequest[source] = nil, nil end)
print(('[HSC Winterfest] Shared activity engine ready • season %s'):format(season))

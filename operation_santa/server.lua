-- HSC Winterfest / Operation Santa, chapters 1-2. SERVER authoritative.
local cfg = Config.OperationSanta
if not cfg or cfg.Enabled == false then
    print('[HSC Operation Santa] Disabled (Config.OperationSanta.Enabled = false).')
    return
end

local STEPS = cfg.Steps or {}
local MAX_STEP = #STEPS + 1
local PREFIX = '[HSC Operation Santa] '
local locks = {}
local blockedLogs = {}

local function log(message) print(PREFIX .. message) end
local function isAdmin(source)
    return source == 0 or IsPlayerAceAllowed(source, cfg.AdminAce or 'winterfest.admin')
end

local function getKey(source)
    if source == 0 or not GetPlayerName(source) then return nil, 'Player is not online.' end
    if GetResourceState('qbx_core') == 'started' then
        local ok, player = pcall(function() return exports.qbx_core:GetPlayer(source) end)
        if not ok or not player or not player.PlayerData or not player.PlayerData.citizenid then
            return nil, 'Qbox character has not finished loading.'
        end
        return ('os:%s:qbx:%s'):format(cfg.SeasonKey, tostring(player.PlayerData.citizenid):gsub('[^%w%-_]', ''))
    end
    -- Only for standalone dev servers without QBX; one save per Rockstar license.
    local license
    for i = 0, GetNumPlayerIdentifiers(source) - 1 do
        local identifier = GetPlayerIdentifier(source, i)
        if identifier and identifier:sub(1, 8) == 'license:' then license = identifier break end
    end
    if not license then return nil, 'Rockstar license identifier not found.' end
    return ('os:%s:license:%s'):format(cfg.SeasonKey, license:sub(9))
end

local function getSaved(key)
    local raw = GetResourceKvpString(key)
    local state
    if raw and raw ~= '' then
        local ok, decoded = pcall(json.decode, raw)
        if ok and type(decoded) == 'table' then state = decoded end
    end
    state = state or { step = 0, history = {}, chapters = {} }
    state.history = type(state.history) == 'table' and state.history or {}
    state.chapters = type(state.chapters) == 'table' and state.chapters or {}
    state.step = math.floor(tonumber(state.step) or 0)
    if state.step < 0 then state.step = 0 end
    if state.step > MAX_STEP then state.step = MAX_STEP end
    return state
end

local function save(key, state)
    SetResourceKvp(key, json.encode(state))
end

local function positionFor(step)
    local pos
    if step.Npc then
        local npc = cfg.NPCs and cfg.NPCs[step.Npc]
        pos = npc and npc.Position
    else
        pos = cfg.Locations and cfg.Locations[step.Location]
    end
    if not pos or not pos.x or not pos.y or not pos.z then
        return nil, 'Objective ' .. tostring(step.Id) .. ' has no configured position.'
    end
    return pos
end

local function checkMapAvailability(step)
    if not step or not step.RequiresMaps then return true end
    for _, mapName in ipairs(step.RequiresMaps) do
        local ok, available, reason = false, false, nil
        -- If Prompt Sandy bridge is installed, use its authoritative server export.
        if Config.PromptSandyBridge and Config.PromptSandyBridge.Enabled then
            ok, available, reason = pcall(function()
                return exports[GetCurrentResourceName()]:IsMapAvailable(mapName)
            end)
            if ok and not available then
                return false, reason or ('Required map missing: ' .. mapName)
            end
        end
        if not ok then
            -- Safe fallback if the bridge is not loaded: resolve configured aliases.
            local aliases = Config.PromptSandyBridge and Config.PromptSandyBridge.Maps
            local resourceList = aliases and aliases[mapName] and aliases[mapName].resources
            resourceList = resourceList or {mapName}
            local started = false
            for _, resource in ipairs(resourceList) do
                if GetResourceState(resource) == 'started' then started = true break end
            end
            if not started then return false, 'Required map missing or stopped: ' .. mapName end
        end
    end
    return true
end

local function snapshot(state)
    local result = { ok = true, started = state.step > 0, finished = state.step >= MAX_STEP,
        step = state.step, total = #STEPS, chapters = state.chapters, history = state.history }
    local step = STEPS[state.step]
    if step then
        result.chapter = step.Chapter
        result.objectiveId = step.Id
        local position, missing = positionFor(step)
        if not position then
            result.blocked = true
            result.reason = missing
        else
            local allowed, reason = checkMapAvailability(step)
            result.blocked = not allowed
            result.reason = reason
            if not allowed and not blockedLogs[step.Id] then
                blockedLogs[step.Id] = true
                log(('DISABLED %s: %s'):format(step.Title, tostring(reason)))
            elseif allowed then
                blockedLogs[step.Id] = nil
            end
        end
    end
    return result
end

lib.callback.register('hsc_winterfest:os:get', function(source)
    local key, reason = getKey(source)
    if not key then return {ok = false, message = reason} end
    return snapshot(getSaved(key))
end)

local function isCloseEnough(source, pos)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return false end
    local p = GetEntityCoords(ped)
    local limit = math.min(7.0, tonumber(cfg.ServerMaxDistance) or 4.5)
    return #(p - vector3(pos.x, pos.y, pos.z)) <= limit
end

lib.callback.register('hsc_winterfest:os:advance', function(source, action, objectiveId, payload)
    if WinterfestPromptSandy then
        local available, reason = WinterfestPromptSandy.IsActivityAvailable('OperationSanta')
        if not available then return {ok=false, message=reason} end
    end
    local key, identityError = getKey(source)
    if not key then return {ok = false, message = identityError} end
    local state = getSaved(key)

    if action == 'start' then
        if state.step ~= 0 then return {ok = false, message = 'Mission already started.', state = snapshot(state)} end
        state.step = 1
        save(key, state)
        return {ok = true, message = 'Chapter 1 started.', state = snapshot(state)}
    end
    if action ~= 'interact' then return {ok = false, message = 'Unknown operation.'} end
    if state.step < 1 then return {ok = false, message = 'Start Operation Santa using /wfos.'} end
    if state.step >= MAX_STEP then return {ok = false, message = 'Chapters 1 and 2 are already complete.'} end

    local objective = STEPS[state.step]
    if type(objectiveId) ~= 'string' or objectiveId ~= objective.Id then
        return {ok = false, message = 'That is not your current objective.'}
    end
    local position, positionError = positionFor(objective)
    if not position then return {ok = false, message = positionError} end
    local available, reason = checkMapAvailability(objective)
    if not available then return {ok = false, message = reason} end
    if not isCloseEnough(source, position) then
        return {ok = false, message = 'Move closer to the mission objective.'}
    end
    local now = GetGameTimer()
    if locks[source] and now - locks[source] < 1100 then
        return {ok = false, message = 'Please wait before interacting again.'}
    end
    locks[source] = now

    if objective.Type == 'puzzle' then
        if type(payload) ~= 'string' and type(payload) ~= 'number' then
            return {ok = false, message = 'Enter the relay code.'}
        end
        local entered = tostring(payload):gsub('%s+', '')
        local answer = OperationSantaSecrets and OperationSantaSecrets.RelayCode
        if not answer or entered ~= tostring(answer) then
            return {ok = false, message = 'Incorrect code. Recheck the ledger and witness notes.'}
        end
    end

    state.history[objective.Id] = os.time()
    local previousChapter = objective.Chapter
    state.step = state.step + 1
    local completedChapter = false
    if not STEPS[state.step] or STEPS[state.step].Chapter ~= previousChapter then
        state.chapters[tostring(previousChapter)] = os.time()
        completedChapter = true
    end
    save(key, state)
    if completedChapter then
        TriggerEvent('hsc_winterfest:operationSanta:chapterCompleted', source, previousChapter)
        log(('Player %s finished Chapter %d.'):format(GetPlayerName(source) or tostring(source), previousChapter))
    end

    local message = state.step >= MAX_STEP
        and 'Chapter 2 complete! Chapter 3: Rescue Santa is next (not yet installed).'
        or STEPS[state.step] and ('Next: ' .. STEPS[state.step].Title)
        or 'Objective completed.'
    return {ok = true, message = message, state = snapshot(state)}
end)

RegisterCommand('wfosadmin', function(source, args)
    if not isAdmin(source) then return end
    local verb = args[1] or 'help'
    local target = tonumber(args[2])
    if verb == 'help' then
        log('Usage: wfosadmin status <playerId> | reset <playerId> | set <playerId> <step> (when AllowAdminSkip=true)')
        return
    end
    if not target or not GetPlayerName(target) then log('Target must be an online player ID.') return end
    local key, err = getKey(target)
    if not key then log(err) return end
    if verb == 'status' then
        local state = getSaved(key)
        log(('%s: step=%d/%d, chapter1=%s, chapter2=%s'):format(GetPlayerName(target), state.step,
            #STEPS, tostring(state.chapters['1'] ~= nil), tostring(state.chapters['2'] ~= nil)))
        return
    end
    if verb == 'reset' then
        save(key, {step = 0, history = {}, chapters = {}})
        log(('Reset progress for %s.'):format(GetPlayerName(target)))
    elseif verb == 'set' and cfg.AllowAdminSkip then
        local newStep = tonumber(args[3])
        if not newStep or newStep ~= math.floor(newStep) or newStep < 0 or newStep > MAX_STEP then
            log(('Use step 0 through %d.'):format(MAX_STEP))
            return
        end
        local state = getSaved(key)
        state.step = newStep
        save(key, state)
        log(('Set %s to step %d for QA.'):format(GetPlayerName(target), newStep))
    else
        log('This object isn\'t ready yet. Check your current objective in Winterfest or admin skip is disabled.')
        return
    end
    TriggerClientEvent('hsc_winterfest:os:updated', target, 'Operation Santa progress updated by staff.')
end, false)

AddEventHandler('playerDropped', function() locks[source] = nil end)

exports('GetOperationSantaProgress', function(source)
    local key = getKey(source)
    if not key then return nil end
    return snapshot(getSaved(key))
end)

log(('Loaded Chapters 1 and 2 (%d objectives); player progression uses resource KVP.'):format(#STEPS))

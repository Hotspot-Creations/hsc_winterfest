-- #14 Christmas Rescue Missions (v0.6.42)
-- All persistent progress and rewards stay in the Winterfest shared engine.
-- Client NPCs are visual/escort gameplay; never trusted as reward authority.
local W, U = Winterfest, Winterfest.Util
local fail, awardResult, findNext, completedCount = U.Fail, U.AwardResult, U.FindNext, U.CompletedCount
local aidSessions = {}

local function gameplay(cfg)
    return type(cfg.RescueGameplay) == 'table' and cfg.RescueGameplay or {}
end

local function isNear(src, node, radius)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local pos = GetEntityCoords(ped)
    return pos and #(pos - node.coords) <= radius
end

-- Called BEFORE the client begins its aid animation. A short-lived token is
-- specific to the player's current assigned civilian; previous/replayed tokens fail.
lib.callback.register('hsc_winterfest:rescues:beginAid', function(src, id)
    local cfg = Config.Activities and Config.Activities.Rescues
    if not cfg or not cfg.Enabled then return fail('Christmas Rescue Missions are disabled.') end
    if type(id) ~= 'string' or #id > 40 then return fail('Invalid rescue location.') end
    local node = U.NodeById(cfg, id)
    if not node or id == 'dispatch' then return fail('This is not a rescue location.') end
    if not isNear(src, node, Config.ActivityServerDistance or 6.0) then
        return fail('Get closer to the civilian before beginning first aid.')
    end
    local ped = GetPlayerPed(src)
    if GetEntityHealth(ped) <= 0 then return fail('You cannot rescue anyone while incapacitated.') end
    local _, _, state = U.PlayerLoad(src)
    if not state then return fail('A Rockstar license is required for activity progress.') end
    local m = U.ModuleState(state, 'Rescues')
    if m.completed or m.phase ~= 'find' or m.active ~= id then
        return fail('This is not your currently assigned rescue call. Visit dispatch first.')
    end
    if os.time() - (m.started or 0) < (cfg.MinimumRescueSeconds or 25) then
        return fail('The trip was too fast. Travel to the civilian normally.')
    end
    local token = ('rescue:%s:%s:%s'):format(src, os.time(), math.random(100000, 999999))
    aidSessions[src] = { token = token, id = id, at = os.time() }
    return { ok = true, token = token }
end)

RegisterNetEvent('hsc_winterfest:rescues:cancelAid', function(token)
    local s = aidSessions[source]
    if s and s.token == token then aidSessions[source] = nil end
end)

local function processRescue(src, name, cfg, m, state, node, idx, reply)
    if m.completed then return fail('All winter rescue calls completed.') end
    local settings = gameplay(cfg)
    if node.id == 'dispatch' then
        if m.phase == 'return' then
            if settings.RequireEscort ~= false and reply ~= 'escort-arrived' then
                return fail('Bring the rescued civilian to dispatch before checking in.')
            end
            if os.time() - (m.started or 0) < math.max(5, tonumber(settings.MinReturnSeconds) or 15) then
                return fail('The return trip was too short. Return safely with the civilian.')
            end
            local completedId = m.active
            if not completedId or m.done[completedId] then return fail('No active civilian to check in.') end
            m.done[completedId] = true
            m.active, m.phase, m.started = nil, nil, nil
            aidSessions[src] = nil
            local count = completedCount(m)
            local targetCount = math.max(0, #(cfg.Nodes or {}) - 1)
            if count >= targetCount then m.completed = true end
            local result = awardResult(state, cfg, (cfg.Reward or 0) +
                (m.completed and (cfg.CompletionReward or 0) or 0),
                m.completed and 'All winter rescue calls complete!' or
                    ('Rescue %s/%s checked in. Speak to dispatch for the next call.'):format(count, targetCount),
                'rescue')
            result.rescuePhase = m.completed and 'complete' or 'idle'
            return result
        end
        if m.active then return fail('Your existing rescue call is still active.') end
        local nextCall = findNext(cfg, m, 2)
        if not nextCall then return fail('No rescue calls remain.') end
        m.active, m.phase, m.started = nextCall.id, 'find', os.time()
        aidSessions[src] = nil
        return { ok = true, message = 'Dispatch assigned: ' .. nextCall.label .. '. Travel there and provide first aid.',
            waypoint = nextCall.coords, rescuePhase = 'find', rescueId = nextCall.id }
    end
    if m.phase ~= 'find' or m.active ~= node.id then
        return fail('This is not your active rescue assignment.')
    end
    if os.time() - (m.started or 0) < (cfg.MinimumRescueSeconds or 25) then
        return fail('The trip was too fast. Travel to the civilian normally.')
    end
    local s = aidSessions[src]
    if not s or s.id ~= node.id or s.token ~= reply then
        return fail('Check on the civilian and complete first aid before rescuing them.')
    end
    local elapsed = os.time() - s.at
    if elapsed > 90 then aidSessions[src] = nil return fail('Your first-aid attempt expired. Try again.') end
    local minAid = math.max(1, tonumber(settings.MinAidSeconds) or 4)
    if elapsed < minAid then return fail('Finish checking the civilian before continuing.') end
    aidSessions[src] = nil
    m.phase, m.started = 'return', os.time()
    return { ok = true, message = node.label .. ' is safe. Escort them back to Winter Rescue Dispatch.',
        waypoint = cfg.Nodes[1].coords, effect = 'rescue', rescuePhase = 'return', rescueId = node.id }
end

W.Register('Rescues', 'rescue', processRescue)
AddEventHandler('playerDropped', function() aidSessions[source] = nil end)

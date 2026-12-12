-- HSC Winterfest v0.6.48: server-authorised control centre for existing fireworks.
-- Reuses wfcelebrate and wffireworks commands; does NOT replace either controller.
local cfg = Config.ControlCenter or {}
if cfg.Enabled == false then return end

local lastAction = {}
local PREFIX = '[HSC Winterfest Control Centre] '

local function authorize(src)
    if not src or src <= 0 then return false, 'This control is in-game only.' end
    if not IsPlayerAceAllowed(src, cfg.RequiredAce or 'winterfest.admin') then
        return false, 'You need Winterfest staff permission.'
    end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false, 'Player not available.' end
    local center = cfg.Center
    if not center then return false, 'Control centre position is missing.' end
    local pos = GetEntityCoords(ped)
    if not pos then return false, 'Cannot check your position.' end
    local dx,dy,dz = pos.x-center.x, pos.y-center.y, pos.z-center.z
    local distance = math.sqrt(dx*dx + dy*dy + dz*dz)
    if distance > (tonumber(cfg.SecurityDistance) or 6.0) then
        return false, 'Go to the Winterfest fireworks control centre.'
    end
    return true
end

local function fireworksPresent()
    -- A file-presence check is only a hint. The actual command must also be registered.
    return LoadResourceFile(GetCurrentResourceName(), 'fireworks/server.lua') ~= nil
end

local function details(src)
    local ok, reason = authorize(src)
    if not ok then return { ok = false, message = reason } end
    local W = Winterfest
    local global = W and W.Util and W.Util.Global or {}
    local celebration = global.celebration or {}
    return {
        ok = true,
        celebrationActive = celebration.active == true,
        celebrationCycle = tonumber(celebration.cycle) or 0,
        spirit = tonumber(global.spirit) or 0,
        goal = tonumber(Config.SpiritGoal) or 0,
        fireworksFilesFound = fireworksPresent(),
    }
end

lib.callback.register('hsc_winterfest:controlcenter:get', details)

local function notify(src, message, kind)
    TriggerClientEvent('hsc_winterfest:controlcenter:feedback', src, message, kind or 'inform')
end

local allowed = {
    celebration_start = 'wfcelebrate start',
    celebration_show = 'wfcelebrate show',
    celebration_stop = 'wfcelebrate stop',
    celebration_status = 'wfcelebrate status',
    custom_maps = 'wffireworks maps',
    custom_status = 'wffireworks status',
    custom_stop = 'wffireworks stop',
}

RegisterNetEvent('hsc_winterfest:controlcenter:action', function(action, parameter)
    local src = source
    local ok, reason = authorize(src)
    if not ok then return notify(src, reason, 'error') end
    if type(action) ~= 'string' then return notify(src, 'Invalid request.', 'error') end

    local now = GetGameTimer()
    if now - (lastAction[src] or -5000) < 1000 then
        return notify(src, 'Please wait before sending another command.', 'error')
    end
    lastAction[src] = now

    local command = allowed[action]
    if action:sub(1,7) == 'custom_' and not fireworksPresent() then
        return notify(src, 'fireworks/server.lua is not installed in this resource; existing fireworks controller not detected.', 'error')
    end

    if action == 'custom_start' then
        if type(parameter) ~= 'string' or #parameter == 0 or #parameter > 32
            or not parameter:match('^[%w_-]+$') then
            return notify(src, 'Enter a valid fireworks section name (letters, numbers, - or _).', 'error')
        end
        command = 'wffireworks start ' .. parameter:lower()
    end
    if not command then return notify(src, 'Unknown control centre action.', 'error') end

    -- The remote client never supplies arbitrary console commands. Server maps a
    -- small set of vetted actions and validates ACE + position first.
    print(PREFIX .. ('player=%s requested %s'):format(GetPlayerName(src) or tostring(src), command))
    ExecuteCommand(command)

    if action == 'custom_maps' or action == 'custom_status' or action == 'celebration_status' then
        notify(src, 'Requested status printed in the server console.', 'inform')
    elseif action == 'custom_start' then
        notify(src, ('Requested custom fireworks section: %s. Check console if it does not start.'):format(parameter), 'success')
    else
        notify(src, ('Sent %s.'):format(command), 'success')
    end
end)

AddEventHandler('playerDropped', function() lastAction[source] = nil end)
print(PREFIX .. 'READY v0.6.48; location: 2069.3000, 3941.7925, 32.6615')

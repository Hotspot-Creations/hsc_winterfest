-- HSC Winterfest | Easter Egg bell visual + diagnostics (Lua 5.4)
-- Non-networked client-side objects only; safe for OneSync.
-- Does NOT modify Easter egg interactions, rewards, or GPS/blips.

if type(Config) ~= 'table' or type(Config.WinterfestBellProp) ~= 'table' then
    print('^1[HSC Winterfest/Bell] Config is missing! Load secrets/bell_prop_config.lua in shared_scripts BEFORE this client file.^0')
    return
end

local cfg = Config.WinterfestBellProp
if cfg.Enabled == false then
    print('[HSC Winterfest/Bell] Bell is disabled in config.')
    return
end

local bell = nil
local testBell = nil
local nextAttempt = 0
local warnedRange = false
local warnedFailure = false

local function log(message, errorLevel)
    print(('%s[HSC Winterfest/Bell] %s^0'):format(errorLevel and '^1' or '^3', tostring(message)))
end

local function notify(message, errorLevel)
    log(message, errorLevel)
    if lib and lib.notify then
        lib.notify({
            title = 'Winterfest Bell',
            description = tostring(message),
            type = errorLevel and 'error' or 'inform',
            duration = 6500,
        })
    end
end

local function clearEntity(entity)
    if entity and DoesEntityExist(entity) then
        SetEntityAsMissionEntity(entity, true, true)
        DeleteEntity(entity)
    end
end

local function clearBell()
    clearEntity(bell)
    bell = nil
end

local function clearTestBell()
    clearEntity(testBell)
    testBell = nil
end

local function checkModel(name)
    if type(name) ~= 'string' or name == '' then
        return nil, 'Model is empty. Set Model in secrets/bell_prop_config.lua.'
    end
    local hash = joaat(name)
    local cdimage = IsModelInCdimage(hash)
    local valid = IsModelValid(hash)
    log(('Model=%s hash=%s inCdimage=%s valid=%s'):format(name, tostring(hash), tostring(cdimage), tostring(valid)), not (cdimage and valid))
    if not cdimage or not valid then
        return nil, ('Model %s cannot be requested here. If it is a Cayo Perico interior object, its interior archetype may not be streamed at this location. Try /wfbelltest cone to verify that spawning works.'):format(name)
    end
    return hash
end

local function createBell(name, coords, ground, label)
    if not coords or not coords.x or not coords.y or not coords.z then
        return nil, 'Coordinates are missing or invalid. Set Coords in secrets/bell_prop_config.lua.'
    end

    local hash, reason = checkModel(name)
    if not hash then return nil, reason end

    RequestModel(hash)
    local deadline = GetGameTimer() + (tonumber(cfg.LoadTimeoutMs) or 7000)
    while not HasModelLoaded(hash) and GetGameTimer() < deadline do
        Wait(50)
    end
    if not HasModelLoaded(hash) then
        SetModelAsNoLongerNeeded(hash)
        return nil, ('Model %s did not load before timeout. Interior-only assets may need their YTYP archetype streamed.'):format(name)
    end

    local entity = CreateObjectNoOffset(hash, coords.x, coords.y, coords.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not entity or entity == 0 or not DoesEntityExist(entity) then
        return nil, ('CreateObjectNoOffset failed for %s.'):format(name)
    end

    SetEntityHeading(entity, coords.w or 0.0)
    SetEntityCollision(entity, cfg.Collision == true, cfg.Collision == true)
    SetEntityVisible(entity, true, false)
    SetEntityAlpha(entity, 255, false)
    SetEntityInvincible(entity, true)
    if ground then PlaceObjectOnGroundProperly(entity) end
    FreezeEntityPosition(entity, true)

    local finalCoords = GetEntityCoords(entity)
    log(('%s spawned %s at %.2f, %.2f, %.2f (requested %.2f, %.2f, %.2f)'):format(
        label or 'Bell', name, finalCoords.x, finalCoords.y, finalCoords.z,
        coords.x, coords.y, coords.z
    ), false)
    return entity
end

local function spawnConfigured()
    clearBell()
    local object, reason = createBell(cfg.Model, cfg.Coords, cfg.PlaceOnGround == true, 'Configured bell')
    if not object then
        if cfg.DebugLogs ~= false or not warnedFailure then
            log(reason, true)
        end
        warnedFailure = true
        return false
    end
    bell = object
    warnedFailure = false
    return true
end

local function distanceFromBell()
    local coords = cfg.Coords
    if not coords or not coords.x or not coords.y or not coords.z then return nil end
    return #(GetEntityCoords(PlayerPedId()) - vector3(coords.x, coords.y, coords.z))
end

if cfg.DebugCommands then
    RegisterCommand('wfbellpos', function()
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)
        local heading = GetEntityHeading(ped)
        log(('Your position: vector4(%.4f, %.4f, %.4f, %.2f)'):format(pos.x, pos.y, pos.z, heading))
        notify('Your coordinates were printed to F8. Use these for Config.WinterfestBellProp.Coords.', false)
    end, false)

    RegisterCommand('wfbellstatus', function()
        local d = distanceFromBell()
        local c = cfg.Coords
        log(('Enabled=%s Model=%s SpawnDistance=%.1f CurrentDistance=%s Spawned=%s'):format(
            tostring(cfg.Enabled), tostring(cfg.Model), tonumber(cfg.SpawnDistance) or 125.0,
            d and ('%.1f'):format(d) or 'NO COORDS',
            tostring(bell ~= nil and DoesEntityExist(bell))
        ))
        if c then log(('Configured location: %.2f, %.2f, %.2f, heading %.2f'):format(c.x, c.y, c.z, c.w or 0.0)) end
        local hash, reason = checkModel(cfg.Model)
        if not hash then log(reason, true) end
        notify('Bell status printed to F8. Check distance and model validity.', not hash)
    end, false)

    RegisterCommand('wfbelltest', function(_, args)
        clearTestBell()
        local testModel = args and args[1] == 'cone' and 'prop_roadcone02a' or cfg.Model
        local ped = PlayerPedId()
        local pos = GetOffsetFromEntityInWorldCoords(ped, 0.0, 2.5, -0.85)
        local heading = GetEntityHeading(ped)
        local object, reason = createBell(testModel, vector4(pos.x, pos.y, pos.z, heading), true, 'Test')
        if not object then
            notify(reason, true)
            return
        end
        testBell = object
        notify(('Spawned %s ahead of you. This tests the model independently of the configured coordinates.'):format(testModel), false)
    end, false)

    RegisterCommand('wfbellretry', function()
        local d = distanceFromBell()
        if not d then notify('Set coordinates first.', true) return end
        local maxDistance = tonumber(cfg.SpawnDistance) or 125.0
        if d > maxDistance then
            notify(('You are %.0f m away; come within %.0f m of the configured bell. Use /wfbelltest to test at your current position.'):format(d, maxDistance), true)
            return
        end
        nextAttempt = GetGameTimer() + (tonumber(cfg.RetryAfterMs) or 30000)
        local worked = spawnConfigured()
        notify(worked and 'Bell spawned. Check its placement and visibility.' or 'Bell spawn failed. Open F8 to see why.', not worked)
    end, false)
end

CreateThread(function()
    if not cfg.Coords or not cfg.Coords.x or not cfg.Coords.y or not cfg.Coords.z then
        log('Missing Coords. Set Config.WinterfestBellProp.Coords in secrets/bell_prop_config.lua.', true)
        return
    end
    log(('Started: model=%s coords=%.2f, %.2f, %.2f; diagnostic commands=%s'):format(
        tostring(cfg.Model), cfg.Coords.x, cfg.Coords.y, cfg.Coords.z, tostring(cfg.DebugCommands == true)
    ), false)

    local spawnDistance = tonumber(cfg.SpawnDistance) or 125.0
    local despawnDistance = math.max(spawnDistance + 10.0, tonumber(cfg.DespawnDistance) or 155.0)
    local retryDelay = tonumber(cfg.RetryAfterMs) or 30000

    while true do
        local d = distanceFromBell()
        if not d then break end
        if bell and DoesEntityExist(bell) then
            if d > despawnDistance then clearBell() end
        else
            bell = nil
            if d <= spawnDistance and GetGameTimer() >= nextAttempt then
                nextAttempt = GetGameTimer() + retryDelay
                spawnConfigured()
            elseif d > spawnDistance and cfg.DebugLogs and not warnedRange then
                log(('You are %.0f m from bell (spawn requires %.0f m). Use /wfbelltest to spawn ahead of you or move to configured Coords.'):format(d, spawnDistance), false)
                warnedRange = true
            end
        end
        Wait(d < despawnDistance + 40.0 and 1000 or 3000)
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        clearBell()
        clearTestBell()
    end
end)

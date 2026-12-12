-- HSC Winterfest v0.6.47: paced individual fireworks with client runtime diagnostics.
-- Particle effects are client-local and triggered by server broadcasts. No streamed assets needed.
local fxBusy = false
local currentShowId = nil
local RUNTIME_VERSION = '0.6.47'
local warnedLegacyMode = false
local assetName = 'scr_indep_fireworks'
local assetReady = false

local function getCfg()
    local activities = Config and Config.Activities
    return activities and activities.Celebration or nil
end

print('[HSC Winterfest Celebration] CLIENT LOADED v' .. RUNTIME_VERSION)

local function getShowConfig()
    local cfg = getCfg()
    return cfg and type(cfg.Show) == 'table' and cfg.Show or {}
end

local function loadParticleAsset()
    if assetReady and HasNamedPtfxAssetLoaded(assetName) then return true end
    RequestNamedPtfxAsset(assetName)
    local deadline = GetGameTimer() + 5000
    while not HasNamedPtfxAssetLoaded(assetName) and GetGameTimer() < deadline do Wait(50) end
    assetReady = HasNamedPtfxAssetLoaded(assetName)
    if not assetReady then
        print('[HSC Winterfest Celebration] Could not load firework particle dictionary.')
    end
    return assetReady
end

local function spawnParticle(effect, coords, scale)
    UseParticleFxAssetNextCall(assetName)
    return StartParticleFxNonLoopedAtCoord(effect, coords.x, coords.y, coords.z,
        0.0, 0.0, 0.0, scale, false, false, false)
end

local function venueCoords()
    local cfg = getCfg()
    local result = {}
    if cfg and type(cfg.FireworksLocations) == 'table' then
        for _, pos in ipairs(cfg.FireworksLocations) do
            if pos and pos.x and pos.y and pos.z then result[#result + 1] = pos end
        end
    end
    if #result == 0 and cfg and cfg.Nodes and cfg.Nodes[1] then
        local c = cfg.Nodes[1].coords
        if c then result[1] = vec3(c.x, c.y, c.z + 15.0) end
    end
    return result
end

-- #16 v0.6.45: Build a grid of launch points from one recorded centre per platform.
-- Nothing is spawned on platforms: the points are positions used by the existing fireworks PTFX.
-- This only applies when FireworkPlatforms is configured; old FireworksLocations remain supported.
local function configuredPlatformGroups()
    local cfg = getCfg()
    local definitions = cfg and cfg.FireworkPlatforms
    local result = {}
    if type(definitions) ~= 'table' then return result end

    for index, entry in ipairs(definitions) do
        if index > 8 then break end -- safety cap
        if type(entry) == 'table' and entry.Enabled ~= false then
            local center = entry.Center or entry.Coords
            local centerType = type(center)
            if centerType == 'table' or centerType == 'vector3' or centerType == 'vector4' then
                local x, y, z = tonumber(center.x), tonumber(center.y), tonumber(center.z)
                if x and y and z then
                    local heading = math.rad(tonumber(center.w) or tonumber(entry.Heading) or 0.0)
                    local len = math.max(0.5, math.min(50, tonumber(entry.Length) or 9.0))
                    local width = math.max(0.5, math.min(50, tonumber(entry.Width) or 4.0))
                    local rows = math.max(1, math.min(12, math.floor(tonumber(entry.Rows) or 3)))
                    local columns = math.max(1, math.min(12, math.floor(tonumber(entry.Columns) or 4)))
                    local inset = math.max(0, math.min(10, tonumber(entry.Inset) or 0.6))
                    local halfLength = math.max(0, len * 0.5 - inset)
                    local halfWidth = math.max(0, width * 0.5 - inset)
                    local height = tonumber(entry.HeightOffset) or 0.5
                    local rightX, rightY = math.cos(heading), math.sin(heading)
                    local forwardX, forwardY = -math.sin(heading), math.cos(heading)
                    local points = {}
                    for row = 1, rows do
                        local along = rows == 1 and 0 or ((row - 1) / (rows - 1) * 2 - 1) * halfLength
                        for col = 1, columns do
                            local across = columns == 1 and 0 or ((col - 1) / (columns - 1) * 2 - 1) * halfWidth
                            points[#points + 1] = vec3(
                                x + forwardX * along + rightX * across,
                                y + forwardY * along + rightY * across,
                                z + height
                            )
                        end
                    end
                    result[#result + 1] = {
                        name = tostring(entry.Name or ('Platform ' .. index)),
                        center = vec3(x, y, z),
                        points = points,
                        launches = math.max(1, math.min(8, math.floor(tonumber(entry.LaunchesPerWave) or 3)))
                    }
                else
                    print(('[HSC Winterfest Celebration] Platform %d has invalid centre coordinates.'):format(index))
                end
            else
                print(('[HSC Winterfest Celebration] Platform %d missing Center = vec4(...).'):format(index))
            end
        end
    end
    return result
end

local platformPreview = false

-- Standing at the centre of a platform, run /wfplatformrecord large|medium|small.
-- The full config line is printed in F8; nothing is permanently written to the config.
RegisterCommand('wfplatformrecord', function(_, args)
    local name = tostring(args[1] or 'Platform'):gsub('[\r\n\t]', ' '):sub(1, 32)
    local ped = PlayerPedId()
    local c = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    print(('[HSC Winterfest Celebration] Copy into Config.Activities.Celebration.FireworkPlatforms:'))
    print(('    { Name = %q, Center = vec4(%.3f, %.3f, %.3f, %.1f), Length = 9.0, Width = 4.0, Rows = 3, Columns = 4, LaunchesPerWave = 3, HeightOffset = 0.5, Inset = 0.6 },')
        :format(name, c.x, c.y, c.z, heading))
    lib.notify({title = 'Winterfest Platforms', description = 'Centre recorded. Copy the config line from F8.', type = 'success'})
end, false)

RegisterCommand('wfplatformpreview', function()
    platformPreview = not platformPreview
    if not platformPreview then
        lib.notify({title = 'Winterfest Platforms', description = 'Launch-grid preview off.', type = 'inform'})
        return
    end
    local groups = configuredPlatformGroups()
    if #groups == 0 then
        platformPreview = false
        lib.notify({title = 'Winterfest Platforms', description = 'No valid FireworkPlatforms configured yet.', type = 'error'})
        return
    end
    local count = 0
    for _, group in ipairs(groups) do count = count + #group.points end
    lib.notify({title = 'Winterfest Platforms', description = ('Preview on: %d launch points. Use /wfplatformpreview to hide.'):format(count), type = 'success'})
    CreateThread(function()
        while platformPreview do
            local here = GetEntityCoords(PlayerPedId())
            for gi, group in ipairs(configuredPlatformGroups()) do
                local red, green, blue = (gi == 1 and 250 or 70), (gi == 2 and 245 or 130), (gi == 3 and 255 or 75)
                for _, pos in ipairs(group.points) do
                    if #(here - pos) < 135.0 then
                        DrawMarker(1, pos.x, pos.y, pos.z, 0.0, 0.0, 0.0,
                            0.0, 0.0, 0.0, 0.22, 0.22, 0.18, red, green, blue, 155,
                            false, false, 2, false, nil, nil, false)
                    end
                end
            end
            Wait(0)
        end
    end)
end, false)

AddEventHandler('onClientResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then platformPreview = false; currentShowId = nil end
end)

-- Preserve the existing event used after attendance and other activity completions.
RegisterNetEvent('hsc_winterfest:core:localFireworks', function()
    if fxBusy then return end
    fxBusy = true
    CreateThread(function()
        if loadParticleAsset() then
            local here = GetEntityCoords(PlayerPedId())
            local places = { here + vec3(0.0, 0.0, 13.0) }
            for _, pos in ipairs(venueCoords()) do
                if #(here - pos) < 250.0 then places[#places+1] = pos end
            end
            for _, pos in ipairs(places) do
                spawnParticle('scr_indep_firework_starburst', pos, 1.0)
                Wait(400)
            end
        end
        fxBusy = false
    end)
end)

RegisterNetEvent('hsc_winterfest:core:celebrate', function(active)
    if not active then currentShowId = nil end
    lib.notify({
        title = 'Grand Christmas Celebration',
        description = active and 'The celebration has begun! Head to the Winterfest Celebration Square.'
            or 'The Grand Christmas Celebration has ended. Thank you for joining!',
        type = active and 'success' or 'inform', duration = 9500
    })
    -- The server sends a separate countdown and firework waves.
    -- Do not fire another local burst here, or players see duplicated effects.
end)

RegisterNetEvent('hsc_winterfest:celebration:countdown', function(seconds, segments, mode, showId)
    print(('[HSC Winterfest Celebration] CLIENT v%s countdown: mode=%s count=%s id=%s')
        :format(RUNTIME_VERSION, tostring(mode), tostring(segments), tostring(showId)))
    if mode == 'waves' and getShowConfig().LaunchMode == 'single' then
        print('[HSC Winterfest Celebration] WARNING: server is sending LEGACY WAVES despite client Show.LaunchMode=single. Check the deployed celebration/server.lua and restart the resource.')
    end
    currentShowId = tonumber(showId)
    local individual = mode == 'single'
    lib.notify({
        title = 'Winterfest Fireworks',
        description = individual
            and ('The grand finale starts in %d seconds — %d individual fireworks!'):format(
                tonumber(seconds) or 0, tonumber(segments) or 0)
            or ('The grand finale starts in %d seconds — %d firework waves!'):format(
                tonumber(seconds) or 0, tonumber(segments) or 0),
        type = 'inform', duration = 8000
    })
    -- Preload during countdown so first single shots don't bunch up while loading.
    if getShowConfig().Mode ~= 'external' then
        CreateThread(function() loadParticleAsset() end)
    end
end)

-- Paced finale: one server-timed particle launch per shot, not bursts from all
-- platforms at once. Point selection is deterministic and identical for clients.
local function coprimeStep(total)
    local function gcd(a, b)
        while b ~= 0 do a, b = b, a % b end
        return a
    end
    local candidate = math.min(37, total - 1)
    if candidate < 1 then return 1 end
    while gcd(candidate, total) ~= 1 do candidate = candidate - 1 end
    return candidate
end

RegisterNetEvent('hsc_winterfest:celebration:shot', function(shotNumber, totalShots, showId)
    local options = getShowConfig()
    if options.Mode == 'external' then return end
    local incomingId = tonumber(showId)
    if currentShowId and incomingId ~= currentShowId then return end

    -- Event gives custom fireworks integrations an individual-shot hook.
    TriggerEvent('hsc_winterfest:celebration:singleShot', shotNumber, totalShots)
    CreateThread(function()
        if not loadParticleAsset() then return end
        if currentShowId and incomingId ~= currentShowId then return end
        local positions = {}
        local platforms = configuredPlatformGroups()
        if #platforms > 0 then
            for _, group in ipairs(platforms) do
                for _, point in ipairs(group.points) do positions[#positions + 1] = point end
            end
        else
            positions = venueCoords() -- legacy fallback, no platform required
        end
        if #positions == 0 then return end

        local shot = math.max(1, math.floor(tonumber(shotNumber) or 1))
        local stride = coprimeStep(#positions)
        local index = ((shot - 1) * stride + 7) % #positions + 1
        local pos = positions[index]
        local here = GetEntityCoords(PlayerPedId())
        local range = math.max(60.0, math.min(750.0, tonumber(options.RenderDistance) or 350.0))
        if #(here - pos) > range then return end
        local scale = math.max(0.3, math.min(2.5, tonumber(options.Scale) or 1.0))
        local effects = {
            'scr_indep_firework_starburst',
            'scr_indep_firework_trailburst',
            'scr_indep_firework_shotburst'
        }
        local effect = effects[((shot - 1) % #effects) + 1]
        spawnParticle(effect, pos, scale)
    end)
end)

RegisterNetEvent('hsc_winterfest:celebration:wave', function(waveNumber, waveTotal)
    local options = getShowConfig()
    if options.LaunchMode == 'single' then
        if not warnedLegacyMode then
            print('[HSC Winterfest Celebration] WARNING: ignoring legacy wave event. Running server script may be outdated. Check wfcelebrate status in server console.')
            warnedLegacyMode = true
        end
        return
    end
    -- Other fireworks resources can listen for this CLIENT event and play their own custom show.
    -- With Mode='external', the built-in particles are skipped; no external dependency is assumed.
    TriggerEvent('hsc_winterfest:celebration:stage', waveNumber, waveTotal)
    if options.Mode == 'external' then return end

    CreateThread(function()
        if not loadParticleAsset() then return end
        local player = GetEntityCoords(PlayerPedId())
        local range = math.max(60.0, math.min(750.0, tonumber(options.RenderDistance) or 350.0))

        -- Platform mode: one centre per platform creates dozens of reusable launch points.
        -- Keep each wave bounded to avoid dropping players' frames during the finale.
        local platforms = configuredPlatformGroups()
        if #platforms > 0 then
            local scale = math.max(0.3, math.min(2.5, tonumber(options.Scale) or 1.0))
            local bursts = math.max(1, math.min(3, math.floor(tonumber(options.BurstsPerWave) or 2)))
            local spacing = math.max(0, math.min(200, math.floor(tonumber(options.PlatformLaunchSpacingMs) or 60)))
            local cap = math.max(3, math.min(36, math.floor(tonumber(options.MaxPlatformShotsPerWave) or 24)))
            local effects = {
                'scr_indep_firework_starburst',
                'scr_indep_firework_trailburst',
                'scr_indep_firework_shotburst'
            }
            local wave = math.max(1, math.floor(tonumber(waveNumber) or 1))
            local finale = wave >= math.max(1, math.floor(tonumber(waveTotal) or wave))
            local count = 0
            for burst = 1, bursts do
                for gi, group in ipairs(platforms) do
                    if #(player - group.center) <= range then
                        local shots = math.min(#group.points, group.launches + (finale and 1 or 0))
                        for shot = 1, shots do
                            if count >= cap then return end
                            -- Deterministic sequence: every player sees the same launch placements.
                            local offset = ((wave - 1) * bursts + burst - 1) * group.launches
                            local index = ((offset + shot - 1) % #group.points) + 1
                            local pos = group.points[index]
                            local effect = effects[((wave + burst + shot + gi - 4) % #effects) + 1]
                            spawnParticle(effect, pos, scale)
                            count = count + 1
                            if spacing > 0 then Wait(spacing) end
                        end
                    end
                end
            end
            return
        end
        local scale = math.max(0.3, math.min(2.5, tonumber(options.Scale) or 1.0))
        local bursts = math.max(1, math.min(3, math.floor(tonumber(options.BurstsPerWave) or 2)))
        local points = {}
        for _, pos in ipairs(venueCoords()) do
            if #(player - pos) <= range then points[#points+1] = pos end
        end
        if #points == 0 then return end
        local effectList = {
            'scr_indep_firework_starburst',
            'scr_indep_firework_trailburst',
            'scr_indep_firework_shotburst'
        }
        local wave = math.max(1, math.floor(tonumber(waveNumber) or 1))
        for burst = 1, bursts do
            for index, pos in ipairs(points) do
                local effect = effectList[((wave + burst + index - 3) % #effectList) + 1]
                local side = (burst - 1) * 1.7
                spawnParticle(effect, vec3(pos.x + side, pos.y - side, pos.z), scale)
            end
            if burst < bursts then Wait(350) end
        end
    end)
end)

RegisterNetEvent('hsc_winterfest:celebration:showEnded', function(showId)
    if showId and currentShowId and tonumber(showId) ~= currentShowId then return end
    currentShowId = nil
    lib.notify({
        title = 'Winterfest Fireworks',
        description = 'The firework finale is complete. The celebration remains open for attendance.',
        type = 'success', duration = 7000
    })
end)

RegisterCommand('wfcelebrationversion', function()
    lib.notify({title = 'Winterfest Fireworks',
        description = 'Client v' .. RUNTIME_VERSION .. ' | requested mode: '
            .. tostring(getShowConfig().LaunchMode or 'single'), type = 'inform', duration = 8000})
    print('[HSC Winterfest Celebration] CLIENT v' .. RUNTIME_VERSION
        .. ' | LaunchMode=' .. tostring(getShowConfig().LaunchMode or 'single'))
end, false)

RegisterCommand('wfcelebration', function()
    local cfg = getCfg()
    if not cfg or cfg.Enabled == false then
        return lib.notify({ title = 'Winterfest', description = 'Celebration is disabled.', type = 'error' })
    end
    local ok, state = pcall(function()
        return lib.callback.await('hsc_winterfest:core:getActivity', false, 'Celebration')
    end)
    if not ok or type(state) ~= 'table' or not state.ok then
        return lib.notify({ title = 'Winterfest', description = 'Unable to fetch celebration status.', type = 'error' })
    end
    local venue = cfg.Nodes and cfg.Nodes[1]
    local goal = math.max(1, tonumber(state.spiritGoal) or 1)
    local points = tonumber(state.globalSpirit) or 0
    lib.registerContext({
        id = 'hsc_wf_celebration_status',
        title = 'Grand Christmas Celebration',
        options = {
            { title = state.celebration and 'Celebration is active' or 'Celebration not started',
              description = ('Community Spirit: %d / %d'):format(points, goal),
              icon = 'star', disabled = true },
            { title = 'Show Celebration Square on GPS',
              description = venue and venue.label or 'Festival venue not configured',
              icon = 'map-location-dot', disabled = not (venue and venue.coords),
              onSelect = function()
                  if venue and venue.coords then SetNewWaypoint(venue.coords.x, venue.coords.y) end
              end },
            { title = 'Claim your celebration attendance reward',
              description = 'When active, visit the square and interact with the celebration point.',
              icon = 'gift', disabled = true },
        }
    })
    lib.showContext('hsc_wf_celebration_status')
end, false)

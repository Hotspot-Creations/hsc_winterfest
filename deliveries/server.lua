-- Santa's Delivery Service (per-activity gameplay; core stays generic).
-- Supports one-at-a-time parcels or loading the full remaining route once.
local W = Winterfest
local U = W.Util
local fail, findNext, awardResult, completedCount = U.Fail, U.FindNext, U.AwardResult, U.CompletedCount

local function undelivered(cfg, mission)
    local available = {}
    for i = 2, #cfg.Nodes do
        local node = cfg.Nodes[i]
        if not mission.done[node.id] then available[#available + 1] = node end
    end
    return available
end

local function closestLoaded(cfg, mission, origin)
    local choice, best
    for i = 2, #cfg.Nodes do
        local node = cfg.Nodes[i]
        if mission.loaded and mission.loaded[node.id] == true and not mission.done[node.id] then
            local dx = node.coords.x - origin.x
            local dy = node.coords.y - origin.y
            local squared = dx * dx + dy * dy
            if not best or squared < best then choice, best = node, squared end
        end
    end
    return choice
end

local function loadedCount(mission)
    local result = 0
    for id, loaded in pairs(mission.loaded or {}) do
        if loaded and not mission.done[id] then result = result + 1 end
    end
    return result
end

local function processDelivery(src, name, cfg, m, state, node, index, reply)
    if m.completed then return fail('You have delivered every package!') end

    if node.id == 'pickup' then
        if m.active or loadedCount(m) > 0 then
            return fail('You still have parcels to deliver. Finish your current load first.')
        end
        local available = undelivered(cfg, m)
        if #available == 0 then return fail('No more deliveries remain.') end

        local mode = reply or 'single' -- Compatible with saved states and older clients.
        if mode == 'one' then mode = 'single' end
        if mode ~= 'single' and mode ~= 'all' then return fail('Invalid parcel collection option.') end
        local batchSettings = cfg.BatchDelivery or {}
        if mode == 'all' and batchSettings.Enabled == false then
            return fail('Loading multiple parcels is disabled on this server.')
        end

        m.started = os.time()
        m.lastDropAt = nil
        if mode == 'all' then
            m.loaded = {}
            local max = math.max(1, math.min(#cfg.Nodes - 1, math.floor(tonumber(batchSettings.MaxParcels) or (#cfg.Nodes - 1))))
            for i = 1, math.min(#available, max) do
                m.loaded[available[i].id] = true
            end
            m.mode = 'all'
            local nextDrop = closestLoaded(cfg, m, node.coords)
            m.active = nextDrop and nextDrop.id or nil -- Recommended GPS stop, not a required order.
            return { ok = true,
                message = ('Loaded %d parcels. Deliver them in any order without returning to the airfield.'):format(loadedCount(m)),
                waypoint = nextDrop and nextDrop.coords or nil, loadedCount = loadedCount(m),
                effect = 'delivery-load' }
        end

        m.loaded = nil
        m.mode = 'single'
        local nextDrop = findNext(cfg, m, 2)
        m.active = nextDrop.id
        return { ok = true, message = 'One parcel collected. Deliver to ' .. nextDrop.label .. '.',
            waypoint = nextDrop.coords, loadedCount = 1, effect = 'delivery-load' }
    end

    local isBatch = m.mode == 'all' and type(m.loaded) == 'table'
    if isBatch then
        if not m.loaded[node.id] or m.done[node.id] then
            return fail('That parcel is not in your current delivery load.')
        end
    elseif m.active ~= node.id then
        return fail('This is not your assigned delivery address.')
    end
    if os.time() - (m.started or 0) < (cfg.MinimumDeliverySeconds or 20) then
        return fail('You arrived impossibly quickly. Complete the delivery route normally.')
    end

    m.done[node.id] = true
    m.started = os.time() -- Time check also applies between batch drop-offs.
    m.lastDropAt = m.started
    local message
    local route
    if isBatch then
        m.loaded[node.id] = nil
        local nextDrop = closestLoaded(cfg, m, node.coords)
        m.active = nextDrop and nextDrop.id or nil
        if nextDrop then
            route = nextDrop.coords
            message = ('Delivered! %d parcels remain in your van. Next suggested stop: %s.'):format(loadedCount(m), nextDrop.label)
        else
            route = cfg.Nodes[1].coords
            message = 'All parcels from this load delivered. Return to dispatch if more remain.'
            m.loaded = nil
            m.mode = nil
            m.started = nil
        end
    else
        m.active = nil
        m.started = nil
        route = cfg.Nodes[1].coords
        message = 'Package delivered. Collect the next parcel at Sandy Airfield.'
    end

    if completedCount(m) >= #cfg.Nodes - 1 then
        m.completed = true
        m.active = nil
        m.loaded = nil
        m.mode = nil
        m.started = nil
        route = nil
        message = 'All packages delivered! Merry Christmas!'
    end
    local result = awardResult(state, cfg,
        (cfg.Reward or 0) + (m.completed and (cfg.CompletionReward or 0) or 0),
        message, 'delivery')
    result.waypoint = route
    result.loadedCount = loadedCount(m)
    return result
end

W.Register('Deliveries', 'delivery', processDelivery)
-- Optional, server-owned delivery van. Vehicle spawning and cleanup deliberately
-- stay in this module; the core only notifies us of a successful parcel pickup.
-- OneSync and a current FXServer build are required for server-setter spawning.
local vehicles = {}
local requestBusy = {}
local lastRequest = {}

local function settings()
    local cfg = Config.Activities.Deliveries
    local v = cfg and cfg.Vehicle or {}
    -- Default coordinates are near Sandy Airfield; adjust these for custom maps.
    return cfg, v, v.Spawn or vec4(1728.2, 3288.4, 41.1, 190.0)
end

local function existing(src)
    local entity = vehicles[src]
    if entity and DoesEntityExist(entity) then return entity end
    vehicles[src] = nil
    return nil
end

local function notifyKeys(src, vehicle, assignedPlate)
    local cfg, v = settings()
    if v.Keys == 'none' then return end
    if GetResourceState('qbx_vehiclekeys') == 'started' then
        local ok, err = pcall(function() exports.qbx_vehiclekeys:GiveKeys(src, vehicle, true) end)
        if not ok then print('[HSC Winterfest] qbx_vehiclekeys: ' .. tostring(err)) end
    elseif GetResourceState('qb-vehiclekeys') == 'started' then
        local plate = assignedPlate
        local ok, err = pcall(function() exports['qb-vehiclekeys']:GiveKeys(src, plate) end)
        if not ok then print('[HSC Winterfest] qb-vehiclekeys: ' .. tostring(err)) end
    end
    -- Other key scripts can be integrated here without editing the activity core.
end

local function removeVan(src)
    local entity = vehicles[src]
    vehicles[src] = nil
    if not entity or not DoesEntityExist(entity) then return end
    if GetResourceState('qbx_vehiclekeys') == 'started' then
        pcall(function() exports.qbx_vehiclekeys:RemoveKeys(src, entity, true) end)
    end
    DeleteEntity(entity)
end

lib.callback.register('hsc_winterfest:deliveries:vehicle', function(src, action)
    local cfg, options, spawn = settings()
    if not cfg or not cfg.Enabled or options.Enabled == false then
        return { ok = false, message = 'The Winterfest delivery van is disabled.' }
    end
    if requestBusy[src] then return { ok = false, message = 'Please wait for your previous request.' } end
    if type(action) ~= 'string' or (action ~= 'spawn' and action ~= 'return' and action ~= 'locate') then
        return { ok = false, message = 'Unknown delivery van action.' }
    end
    local now = os.time()
    if lastRequest[src] and now - lastRequest[src] < 2 then
        return { ok = false, message = 'Wait a moment before trying again.' }
    end
    requestBusy[src] = true
    lastRequest[src] = now
    local ok, result = pcall(function()
        local ped = GetPlayerPed(src)
        if not ped or ped == 0 then return { ok = false, message = 'Player not available.' } end
        local here = GetEntityCoords(ped)
        local entity = existing(src)

        if action == 'locate' then
            if not entity then return { ok = false, message = 'No active Winterfest van.' } end
            return { ok = true, message = 'Delivery van located.', netId = NetworkGetNetworkIdFromEntity(entity),
                coords = GetEntityCoords(entity) }
        end
        if action == 'return' then
            if not entity then return { ok = false, message = 'You have no delivery van to return.' } end
            if #(here - GetEntityCoords(entity)) > (options.ReturnDistance or 12.0) then
                return { ok = false, message = 'Get closer to your delivery van before returning it.' }
            end
            -- Do not remove a van from underneath players. Other civilians may
            -- have boarded while the driver was making a delivery.
            for _, id in ipairs(GetPlayers()) do
                local occupantPed = GetPlayerPed(tonumber(id))
                if occupantPed and occupantPed ~= 0 and GetVehiclePedIsIn(occupantPed, false) == entity then
                    return { ok = false, message = 'Everyone must exit the van before it can be returned.' }
                end
            end
            removeVan(src)
            return { ok = true, message = 'Delivery van returned. Thanks for helping Santa!' }
        end

        -- Never spawn a vehicle solely because the client requested one.
        local _, _, state = W.Util.PlayerLoad(src)
        local mission = state and state.modules and state.modules.Deliveries
        if not mission or not mission.active or mission.completed then
            return { ok = false, message = 'Collect a parcel at the dispatch desk first.' }
        end
        if #(here - cfg.Nodes[1].coords) > (options.DispatchDistance or 35.0) then
            return { ok = false, message = 'Delivery vans can only be collected at Sandy Airfield.' }
        end
        if entity then
            return { ok = true, message = 'Your existing delivery van is marked on the map.',
                netId = NetworkGetNetworkIdFromEntity(entity), coords = GetEntityCoords(entity), reused = true }
        end
        for _, other in ipairs(GetAllVehicles()) do
            if DoesEntityExist(other) and #(GetEntityCoords(other) - vec3(spawn.x, spawn.y, spawn.z)) <
                (options.ClearRadius or 4.0) then
                return { ok = false, message = 'The van parking spot is blocked. Move the vehicle and retry /wfdeliveryvan.' }
            end
        end
        local model = tostring(options.Model or 'speedo')
        local vtype = tostring(options.Type or 'automobile')
        local vehicle = CreateVehicleServerSetter(GetHashKey(model), vtype,
            spawn.x, spawn.y, spawn.z, spawn.w)
        if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
            return { ok = false, message = 'Could not spawn the van. Check the vehicle model in the config.' }
        end
        vehicles[src] = vehicle
        SetEntityRoutingBucket(vehicle, GetPlayerRoutingBucket(src))
        SetEntityOrphanMode(vehicle, 2) -- Keep it around until we explicitly clean it up.
        local plate = ('WF%06d'):format(src % 1000000)
        pcall(function() SetVehicleNumberPlateText(vehicle, plate) end)
        notifyKeys(src, vehicle, plate)
        local netId = NetworkGetNetworkIdFromEntity(vehicle)
        if not netId or netId == 0 then
            removeVan(src)
            return { ok = false, message = 'The van could not be networked. Confirm OneSync is enabled.' }
        end
        return { ok = true, message = 'Your Christmas delivery van is parked nearby.',
            netId = netId, coords = vec3(spawn.x, spawn.y, spawn.z), plate = plate, reused = false }
    end)
    requestBusy[src] = nil
    if not ok then
        removeVan(src) -- Also clean up vehicles created just before a failed setup native.
        print('[HSC Winterfest] Delivery van failure: ' .. tostring(result))
        return { ok = false, message = 'Delivery van unavailable. Check the server console.' }
    end
    return result
end)

AddEventHandler('playerDropped', function()
    local src = source
    removeVan(src)
    requestBusy[src] = nil
    lastRequest[src] = nil
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src in pairs(vehicles) do removeVan(src) end
end)

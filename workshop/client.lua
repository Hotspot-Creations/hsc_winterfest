-- HSC Winterfest / Activity #12: Toy Workshop tables
-- Client-side table props with optional invisible collision stand-ins. Gameplay/rewards remain server-authoritative.
-- Loaded via 'workshop/client.lua' in fxmanifest.lua client_scripts.
local activity = Config and Config.Activities and Config.Activities.Workshop
local tableConfig = activity and activity.Table
if not (activity and activity.Enabled and tableConfig and tableConfig.Enabled) then return end

local spawned = {}
local modelFailures = {}
local collisionProps = {}

-- The submarine messhall table uses external collision in its original interior.
-- When spawned independently, SetEntityCollision(true, true) cannot supply that missing geometry.
-- Use locally spawned invisible props with embedded collision as a physical stand-in.
local function configValue(entry, name, default)
    if entry and entry[name] ~= nil then return entry[name] end
    if tableConfig and tableConfig[name] ~= nil then return tableConfig[name] end
    return default
end

local function proxySettings(entry, visualModel)
    local global = tableConfig.CollisionProxy or {}
    local localConfig = entry.CollisionProxy or {}
    local function setting(name, default)
        if localConfig[name] ~= nil then return localConfig[name] end
        if global[name] ~= nil then return global[name] end
        return default
    end
    local autoEnable = visualModel == 'h4_int_sub_messhalltable'
    local enabled = setting('Enabled', autoEnable)
    return enabled == true, setting, global
end

local function modelBounds(hash, fallbackMin, fallbackMax)
    local ok, minimum, maximum = pcall(GetModelDimensions, hash)
    if ok and minimum and maximum and type(minimum.x) == 'number'
        and type(minimum.y) == 'number' and type(minimum.z) == 'number'
        and type(maximum.x) == 'number' and type(maximum.y) == 'number'
        and type(maximum.z) == 'number'
        and maximum.x > minimum.x and maximum.y > minimum.y and maximum.z > minimum.z then
        return minimum, maximum
    end
    return fallbackMin, fallbackMax
end
local function asVec4(entry)
    local coords = entry.Coords or entry.coords
    if not coords or not coords.x or not coords.y or not coords.z then return nil end
    local heading = tonumber(entry.Heading or entry.heading or coords.w or tableConfig.Heading or 0.0) or 0.0
    return coords, heading
end

local function getStations()
    local stations = tableConfig.Stations
    if type(stations) == 'table' and #stations > 0 then return stations end
    if tableConfig.Coords then return { tableConfig } end
    return {} -- Never guess the prop position from the interaction point.
end

local function loadModel(hash)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then return false end
    RequestModel(hash)
    local timeout = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < timeout do Wait(50) end
    return HasModelLoaded(hash)
end

local function deleteStation(key)
    local obj = spawned[key]
    spawned[key] = nil
    local parts = collisionProps[key]
    collisionProps[key] = nil
    if parts then
        for _, proxy in ipairs(parts) do
            if DoesEntityExist(proxy) then
                SetEntityAsMissionEntity(proxy, true, true)
                DeleteObject(proxy)
            end
        end
    end
    if obj and DoesEntityExist(obj) then
        SetEntityAsMissionEntity(obj, true, true)
        DeleteObject(obj)
    end
end

local function createCollisionProxies(tableObj, tableHash, entry, index, visualModel)
    local enabled, setting = proxySettings(entry, visualModel)
    if not enabled then return end

    local proxyName = setting('Model', 'prop_box_wood02a')
    local proxyHash = type(proxyName) == 'number' and proxyName or joaat(proxyName)
    if not loadModel(proxyHash) then
        local failureKey = 'proxy:' .. tostring(proxyName)
        if not modelFailures[failureKey] then
            print(('[HSC Winterfest Workshop] Collision proxy model failed loading: %s'):format(tostring(proxyName)))
            modelFailures[failureKey] = true
        end
        return
    end

    local tmin, tmax = modelBounds(tableHash,
        {x=-1.4, y=-0.6, z=0.0}, {x=1.4, y=0.6, z=0.8})
    local pmin, pmax = modelBounds(proxyHash,
        {x=-0.5, y=-0.5, z=-0.5}, {x=0.5, y=0.5, z=0.5})

    local edgeInset = math.max(0.0, tonumber(setting('EdgeInset', 0.10)) or 0.10)
    local topInset = tonumber(setting('TopInset', 0.03)) or 0.03
    local verticalOffset = tonumber(setting('ZOffset', 0.0)) or 0.0
    local maxParts = math.max(1, math.min(24, math.floor(tonumber(setting('MaxParts', 16)) or 16)))
    local proxySpanX = math.max(0.25, pmax.x - pmin.x)
    local proxySpanY = math.max(0.25, pmax.y - pmin.y)
    local usableX = math.max(0.25, (tmax.x - tmin.x) - 2.0 * edgeInset)
    local usableY = math.max(0.25, (tmax.y - tmin.y) - 2.0 * edgeInset)
    local countX = math.max(1, math.ceil(usableX / (proxySpanX * 0.90)))
    local countY = math.max(1, math.ceil(usableY / (proxySpanY * 0.90)))
    while countX * countY > maxParts do
        if countX >= countY and countX > 1 then
            countX = countX - 1
        elseif countY > 1 then
            countY = countY - 1
        else
            break
        end
    end

    local debugVisible = setting('DebugVisible', false) == true
    local parts = {}
    -- Each prop's top surface is aligned to the visual table's top surface.
    -- GetOffsetFromEntityInWorldCoords handles heading and any ground snapping.
    local z = tmax.z - topInset - pmax.z + verticalOffset
    for x = 1, countX do
        local localX = (tmin.x + tmax.x) / 2.0
        if countX > 1 then
            localX = tmin.x + edgeInset + usableX * (x - 0.5) / countX
        end
        for y = 1, countY do
            local localY = (tmin.y + tmax.y) / 2.0
            if countY > 1 then
                localY = tmin.y + edgeInset + usableY * (y - 0.5) / countY
            end
            local world = GetOffsetFromEntityInWorldCoords(tableObj,
                localX - (pmin.x + pmax.x) / 2.0,
                localY - (pmin.y + pmax.y) / 2.0,
                z)
            local proxy = CreateObjectNoOffset(proxyHash, world.x, world.y, world.z,
                false, false, false)
            if proxy and proxy ~= 0 and DoesEntityExist(proxy) then
                SetEntityAsMissionEntity(proxy, true, true)
                SetEntityHeading(proxy, GetEntityHeading(tableObj))
                SetEntityCollision(proxy, true, true)
                FreezeEntityPosition(proxy, true)
                SetEntityInvincible(proxy, true)
                if not debugVisible then
                    SetEntityVisible(proxy, false, false)
                    SetEntityAlpha(proxy, 0, false)
                end
                parts[#parts + 1] = proxy
            end
        end
    end
    SetModelAsNoLongerNeeded(proxyHash)
    collisionProps[index] = parts
    if #parts == 0 then
        print(('[HSC Winterfest Workshop] Table %d: could not spawn collision proxies'):format(index))
    else
        print(('[HSC Winterfest Workshop] Table %d: %d collision proxies active'):format(index, #parts))
    end
end

local function createStation(entry, index)
    local coords, heading = asVec4(entry)
    if not coords then return end
    local modelName = entry.Model or tableConfig.Model or 'h4_int_sub_messhalltable'
    local hash = type(modelName) == 'number' and modelName or joaat(modelName)
    if not loadModel(hash) then
        local failureKey = tostring(modelName)
        if not modelFailures[failureKey] then
            print(('[HSC Winterfest Workshop] Failed loading table model: %s'):format(failureKey))
            modelFailures[failureKey] = true
        end
        return
    end

    local obj = CreateObjectNoOffset(hash, coords.x + 0.0, coords.y + 0.0, coords.z + 0.0,
        false, false, false)
    if not obj or obj == 0 or not DoesEntityExist(obj) then
        print(('[HSC Winterfest Workshop] Failed spawning table %d'):format(index))
        SetModelAsNoLongerNeeded(hash)
        return
    end

    SetEntityAsMissionEntity(obj, true, true)
    SetEntityHeading(obj, heading)
    if entry.SnapToGround == true or (entry.SnapToGround == nil and tableConfig.SnapToGround == true) then
        -- For outdoor areas. Interior / custom-map props may need this disabled.
        PlaceObjectOnGroundProperly(obj)
    end

    local zOffset = tonumber(entry.ZOffset or tableConfig.ZOffset or 0.0) or 0.0
    if zOffset ~= 0.0 then
        local p = GetEntityCoords(obj)
        SetEntityCoordsNoOffset(obj, p.x, p.y, p.z + zOffset, false, false, false)
    end

    local collision = configValue(entry, 'Collision', true) == true
    SetEntityCollision(obj, collision, collision)
    FreezeEntityPosition(obj, true)
    SetEntityInvincible(obj, true)
    spawned[index] = obj
    if collision then
        createCollisionProxies(obj, hash, entry, index, modelName)
    end
    SetModelAsNoLongerNeeded(hash)
end

local stations = getStations()
if #stations == 0 then
    print('[HSC Winterfest Workshop] Table enabled, but no Table.Coords or Table.Stations configured. Skipping spawn.')
else
    CreateThread(function()
        local spawnDistance = math.max(15.0, tonumber(tableConfig.StreamDistance) or 85.0)
        local removeDistance = math.max(spawnDistance + 15.0, tonumber(tableConfig.RemoveDistance) or 110.0)
        while true do
            local player = PlayerPedId()
            if player and player ~= 0 then
                local p = GetEntityCoords(player)
                for i, entry in ipairs(stations) do
                    local coords = asVec4(entry)
                    if coords then
                        local distance = #(p - vector3(coords.x, coords.y, coords.z))
                        if distance <= spawnDistance then
                            if not spawned[i] or not DoesEntityExist(spawned[i]) then
                                createStation(entry, i)
                            end
                        elseif distance > removeDistance then
                            deleteStation(i)
                        end
                    end
                end
            end
            Wait(1200)
        end
    end)
end

-- Coordinates helper for exact placement. Test mode only; does not edit config.
if Config.Testing and Config.Testing.Enabled then
    RegisterCommand('wfworkshoptable', function()
        local ped = PlayerPedId()
        local c = GetEntityCoords(ped)
        local heading = GetEntityHeading(ped)
        print(('[HSC Winterfest Workshop] Table.Coords = vec4(%.3f, %.3f, %.3f, %.2f)'):
            format(c.x, c.y, c.z, heading))
    end, false)
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for i in pairs(spawned) do deleteStation(i) end
end)

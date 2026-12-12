-- #14 Christmas Rescue Missions (v0.6.42)
-- Each client owns ONLY their local rescue civilian (not networked or persistent).
-- The server owns assignments, time/location checks and reward state.
local cfg = Config.Activities and Config.Activities.Rescues
if not cfg or not cfg.Enabled then return end

if Config.Diagnostics and Config.Diagnostics.Enabled and Config.Diagnostics.RescueNPCs == false then return end
local npc, npcId, phase, activeId = nil, nil, 'idle', nil
local escorting, blip = false, nil
local lastFollow, lastBoardAttempt, lastBoardVehicle, lastSeat = 0, 0, nil, nil
local lastMissingSeatNotice = 0

local function options()
    return type(cfg.RescueGameplay) == 'table' and cfg.RescueGameplay or {}
end
local function allowedNPCs()
    return not (Config.Diagnostics and Config.Diagnostics.Enabled and Config.Diagnostics.RescueNPCs == false)
end
local function notify(msg, success)
    lib.notify({ title = 'Winter Rescue', description = tostring(msg),
        type = success and 'success' or 'inform', duration = 4500 })
end
local function byId(id)
    for _, node in ipairs(cfg.Nodes or {}) do
        if node.id == id then return node end
    end
end
local function exists()
    return npc ~= nil and npc ~= 0 and DoesEntityExist(npc)
end
local function clearNPC()
    if blip and DoesBlipExist(blip) then RemoveBlip(blip) end
    blip = nil
    if exists() then DeletePed(npc) end
    npc, npcId, escorting = nil, nil, false
    lastFollow, lastBoardAttempt, lastBoardVehicle, lastSeat = 0, 0, nil, nil
end
local function spawnNPC(node, usePlayer)
    if not allowedNPCs() or not node then return false end
    if exists() and npcId == node.id then return true end
    clearNPC()
    local opts = options()
    local model = opts.NpcModel or 'a_m_m_tramp_01'
    local hash = type(model) == 'number' and model or GetHashKey(model)
    if not IsModelInCdimage(hash) or not IsModelAPed(hash) then
        print(('[HSC Winterfest Rescue] Invalid NPC model: %s'):format(tostring(model)))
        return false
    end
    RequestModel(hash)
    local deadline = GetGameTimer() + 4000
    while not HasModelLoaded(hash) and GetGameTimer() < deadline do Wait(50) end
    if not HasModelLoaded(hash) then
        print('[HSC Winterfest Rescue] NPC model could not load.')
        return false
    end
    local p = usePlayer and GetEntityCoords(PlayerPedId()) or node.coords
    npc = CreatePed(4, hash, p.x + 1.5, p.y + 0.8, p.z - (usePlayer and 0.2 or 1.0),
        tonumber(node.heading) or 0.0, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not exists() then
        print('[HSC Winterfest Rescue] Failed to create civilian.')
        clearNPC()
        return false
    end
    npcId = node.id
    SetEntityAsMissionEntity(npc, true, true)
    SetEntityInvincible(npc, true)
    SetBlockingOfNonTemporaryEvents(npc, true)
    SetPedCanRagdoll(npc, false)
    SetPedFleeAttributes(npc, 0, false)
    if not usePlayer then
        FreezeEntityPosition(npc, true)
        TaskStartScenarioInPlace(npc, 'WORLD_HUMAN_STAND_MOBILE', 0, true)
    end
    blip = AddBlipForEntity(npc)
    SetBlipSprite(blip, 280)
    SetBlipColour(blip, 2)
    SetBlipScale(blip, 0.66)
    SetBlipAsShortRange(blip, true)
    return true
end
local function beginEscort(id)
    local node = byId(id)
    if not node then return end
    if not exists() or npcId ~= id then spawnNPC(node, true) end
    if exists() then
        escorting = true
        FreezeEntityPosition(npc, false)
        ClearPedTasksImmediately(npc)
        lastFollow = 0
        notify(node.label .. ' is following you. Bring them to dispatch.', true)
    else
        notify('Civilian model unavailable; continue to dispatch. Check F8.', false)
    end
end
local function applyState(progress)
    local newPhase = progress.phase or 'idle'
    local newId = progress.active
    if newPhase == phase and newId == activeId then return end
    if newPhase ~= 'return' or newId ~= npcId then clearNPC() end
    phase, activeId = newPhase, newId
    if phase == 'return' then beginEscort(activeId) end
end

-- Core calls this before sending an action, including actions from the NUI.
WinterfestRescuePrepare = function(node)
    if not node or not node.id then return false end
    if IsPedInAnyVehicle(PlayerPedId(), false) then
        notify('Step out of your vehicle to interact with this rescue mission.', false)
        return false
    end
    if node.id == 'dispatch' then
        -- A client-side escort check is an immersion safeguard; the server still
        -- validates assignment, on-foot proximity and minimum trip duration.
        if phase == 'return' and allowedNPCs() and options().RequireEscort ~= false then
            if not exists() then beginEscort(activeId) end
            if not exists() or #(GetEntityCoords(npc) - GetEntityCoords(PlayerPedId())) >
                (tonumber(options().CheckinDistance) or 12.0) then
                notify('Your rescued civilian is not with you yet. Use /wfrescueassist if stuck.', false)
                return false
            end
            return true, 'escort-arrived'
        end
        return true, 'escort-arrived'
    end
    -- The begin callback validates active dispatch, server position and travel time.
    local result = lib.callback.await('hsc_winterfest:rescues:beginAid', false, node.id)
    if not result or not result.ok then
        notify(result and result.message or 'Rescue call unavailable.', false)
        return false
    end
    if not IsPedInAnyVehicle(PlayerPedId(), false) then
        local completed = lib.progressCircle({
            duration = math.max(4800, tonumber(options().AidDurationMs) or 5500),
            label = 'Checking on ' .. (node.label or 'civilian') .. '...',
            canCancel = true,
            disable = { move = true, car = true, combat = true }
        })
        if not completed then
            TriggerServerEvent('hsc_winterfest:rescues:cancelAid', result.token)
            return false
        end
    end
    if options().SkillCheck ~= false then
        local passed = lib.skillCheck({ 'easy', 'easy' }, { 'w', 'a', 's', 'd' })
        if not passed then
            TriggerServerEvent('hsc_winterfest:rescues:cancelAid', result.token)
            notify('First aid failed. Try again.', false)
            return false
        end
    end
    return true, result.token
end

AddEventHandler('hsc_winterfest:rescues:result', function(id, response)
    if not response or not response.ok then return end
    if response.rescuePhase == 'find' then
        clearNPC()
        phase, activeId = 'find', response.rescueId
    elseif response.rescuePhase == 'return' then
        phase, activeId = 'return', response.rescueId
        beginEscort(activeId)
    elseif response.rescuePhase == 'idle' or response.rescuePhase == 'complete' then
        clearNPC()
        phase, activeId = response.rescuePhase, nil
    end
end)

local function availableSeat(vehicle)
    local max = math.min(12, GetVehicleMaxNumberOfPassengers(vehicle))
    for seat = 0, max - 1 do
        if IsVehicleSeatFree(vehicle, seat) then return seat end
    end
    return nil
end
local function driveWithNPC()
    if not escorting or not exists() then return end
    local player = PlayerPedId()
    local now = GetGameTimer()
    local playerPos, npcPos = GetEntityCoords(player), GetEntityCoords(npc)
    local dist = #(playerPos - npcPos)
    local playerVeh = GetVehiclePedIsIn(player, false)
    if playerVeh ~= 0 then
        if IsPedInVehicle(npc, playerVeh, false) then return end
        local seat = availableSeat(playerVeh)
        if seat == nil then
            if now - lastMissingSeatNotice > 12000 then
                notify('No free passenger seat. Use a vehicle with an empty seat.', false)
                lastMissingSeatNotice = now
            end
            return
        end
        if lastBoardVehicle ~= playerVeh or lastSeat ~= seat then
            lastBoardVehicle, lastSeat = playerVeh, seat
            lastBoardAttempt = now
            TaskEnterVehicle(npc, playerVeh, 8500, seat, 2.0, 1, 0)
        elseif now - lastBoardAttempt > 9000 and IsVehicleSeatFree(playerVeh, seat) then
            -- Fallback for broken GTA pathfinding when the driver pulls away.
            TaskEnterVehicle(npc, playerVeh, 0, seat, 2.0, 16, 0)
            lastBoardAttempt = now
        end
    else
        lastBoardVehicle, lastSeat = nil, nil
        if IsPedInAnyVehicle(npc, false) then
            TaskLeaveVehicle(npc, GetVehiclePedIsIn(npc, false), 0)
            return
        end
        if dist > 65.0 and options().AutoCatchUp ~= false then
            -- Recover a stuck/local ped, never spawn or warp a networked player.
            SetEntityCoordsNoOffset(npc, playerPos.x + 2.0, playerPos.y + 1.5,
                playerPos.z, false, false, false)
            lastFollow = 0
        end
        if now - lastFollow > 6000 then
            TaskFollowToOffsetOfEntity(npc, player, 0.0, -1.6, 0.0, 2.0, -1, 1.8, true)
            lastFollow = now
        end
    end
end

RegisterCommand('wfrescueassist', function()
    if phase ~= 'return' then
        notify('No rescued civilian is currently assigned to you.', false)
        return
    end
    if not exists() then
        beginEscort(activeId)
    elseif #(GetEntityCoords(npc) - GetEntityCoords(PlayerPedId())) > 30.0 then
        local p = GetEntityCoords(PlayerPedId())
        SetEntityCoordsNoOffset(npc, p.x + 2.0, p.y + 1.0, p.z, false, false, false)
        lastFollow = 0
        notify('Civilian caught up with you.', true)
    else
        notify('Your civilian is already nearby.', true)
    end
end, false)

CreateThread(function()
    -- Server state survives resource restarts and reconnects. Local NPCs do not.
    Wait(3000)
    while cfg.Enabled do
        local data = lib.callback.await('hsc_winterfest:core:getActivity', false, 'Rescues')
        if data and data.ok and data.progress then applyState(data.progress) end
        Wait(12000)
    end
end)

CreateThread(function()
    while cfg.Enabled do
        if phase == 'find' and activeId and allowedNPCs() then
            local node = byId(activeId)
            if node then
                local dist = #(GetEntityCoords(PlayerPedId()) - node.coords)
                if dist <= (tonumber(options().SpawnDistance) or 75.0) then
                    if not exists() or npcId ~= activeId then spawnNPC(node, false) end
                elseif dist > (tonumber(options().CleanupDistance) or 110.0) then
                    clearNPC()
                end
            end
        elseif phase == 'return' then
            if not exists() then beginEscort(activeId) end
            driveWithNPC()
        end
        Wait(1200)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then clearNPC() end
end)

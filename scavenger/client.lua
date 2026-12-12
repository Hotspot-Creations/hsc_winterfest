-- HSC Winterfest: Christmas Scavenger Hunt.
-- All world objects are LOCAL and non-networked. No camera, UI focus or weather changes.
-- Rewards and progress are always validated by core/server.lua.
local cfg = Config.Activities and Config.Activities.Scavenger
if not cfg or not cfg.Enabled then return end

local v = cfg.Visuals or {}
local modelDefault = v.Model or 'xm3_prop_xm3_present_01a'
local spawnDistance = math.max(8.0, tonumber(v.SpawnDistance) or 45.0)
local interactDistance = math.max(1.0, math.min(5.0, tonumber(v.InteractDistance) or 2.3))
local pickupDuration = math.max(500, tonumber(v.PickupDurationMs) or 2100)
local active = v.Enabled ~= false
local found, props, failedModels = {}, {}, {}
local progressReady, collecting, promptShown, stopped = false, false, false, false
local lastSync, lastError = -60000, -60000

local function notice(message, success)
    lib.notify({ title = 'Christmas Scavenger Hunt', description = message,
        type = success and 'success' or 'error', duration = 5000 })
end

local function clearPrompt()
    if promptShown then lib.hideTextUI() promptShown = false end
end

local function deleteProp(id)
    local ent = props[id]
    if ent and DoesEntityExist(ent) then
        SetEntityAsMissionEntity(ent, true, true)
        DeleteEntity(ent)
    end
    props[id] = nil
end

-- Never expose collectibles before the server has returned saved discoveries.
local function syncProgress()
    local now = GetGameTimer()
    if now - lastSync < 5000 then return progressReady end
    lastSync = now
    local ok, response = pcall(lib.callback.await, 'hsc_winterfest:core:getActivity', false, 'Scavenger')
    if not ok or not response or not response.ok then
        if now - lastError > 15000 then
            print('[HSC Winterfest/Scavenger] Could not refresh saved finds: ' ..
                tostring((response and response.message) or response))
            lastError = now
        end
        return progressReady
    end
    local saved = response.progress and response.progress.done
    found = type(saved) == 'table' and saved or {}
    progressReady = true
    for id in pairs(props) do if found[id] then deleteProp(id) end end
    return true
end

local function spawnPresent(node)
    if props[node.id] or failedModels[node.id] or not active then return end
    local specified = node.model
    if specified == false then failedModels[node.id] = true return end
    local name = specified or modelDefault
    local hash = type(name) == 'number' and name or GetHashKey(name)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then
        failedModels[node.id] = true
        print(('[HSC Winterfest/Scavenger] Invalid model %s at %s; using marker.'):format(tostring(name), node.id))
        return
    end
    RequestModel(hash)
    local deadline = GetGameTimer() + 1600
    while not HasModelLoaded(hash) and GetGameTimer() < deadline and not stopped do Wait(25) end
    if stopped then return end
    if not HasModelLoaded(hash) then
        failedModels[node.id] = true
        print(('[HSC Winterfest/Scavenger] Failed loading %s; using marker.'):format(tostring(name)))
        return
    end
    local p = node.coords
    local offset = tonumber(node.offsetZ) or 0.0
    local obj = CreateObjectNoOffset(hash, p.x, p.y, p.z + offset, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not obj or obj == 0 then failedModels[node.id] = true return end
    if node.placeOnGround ~= false then PlaceObjectOnGroundProperly(obj) end
    SetEntityHeading(obj, tonumber(node.heading) or 0.0)
    SetEntityCollision(obj, false, false)
    FreezeEntityPosition(obj, true)
    props[node.id] = obj
end

local function pickUp(node)
    if collecting or found[node.id] then return end
    local ped = PlayerPedId()
    if not ped or ped == 0 or IsEntityDead(ped) then return end
    if IsPedInAnyVehicle(ped, false) then
        notice('Get out of your vehicle to collect this present.', false)
        return
    end
    collecting = true
    clearPrompt()
    local completed = lib.progressCircle({
        duration = pickupDuration,
        label = 'Opening ' .. tostring(node.label) .. '...',
        position = 'bottom', canCancel = true,
        anim = { dict = 'pickup_object', clip = 'pickup_low' },
        disable = { move = true, car = true, combat = true }
    })
    if not completed then collecting = false return end
    -- If the player moved via another script, the server's distance check still rejects it.
    local ok, result = pcall(lib.callback.await, 'hsc_winterfest:core:act', false,
        'Scavenger', node.id, '')
    collecting = false
    if not ok or not result then
        notice('The server did not confirm the collectible. Try again.', false)
        return
    end
    if result.ok then
        found[node.id] = true
        deleteProp(node.id)
        if v.PlayPickupSound ~= false then
            PlaySoundFrontend(-1, 'PICK_UP', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        end
        notice(result.message or (node.label .. ' collected!'), true)
    else
        notice(result.message or 'Could not collect this present.', false)
        -- Re-check the server after a duplicate claim (e.g. collected through the dashboard).
        lastSync = -60000
        syncProgress()
    end
end

-- The existing core NUI and ox_lib menus can also complete a Scavenger pickup.
-- Update visuals immediately rather than waiting for the periodic sync.
AddEventHandler('hsc_winterfest:scavenger:collected', function(id)
    if type(id) ~= 'string' then return end
    found[id] = true
    deleteProp(id)
end)

-- Handy command for testers without revealing clues or exact coordinates.
RegisterCommand('wfscavengerstatus', function()
    syncProgress()
    if not progressReady then return notice('Saved hunt progress is not available yet.', false) end
    local total, count = #(cfg.Nodes or {}), 0
    for _, node in ipairs(cfg.Nodes or {}) do if found[node.id] then count = count + 1 end end
    notice(('%d of %d holiday treasures found. Use /wfscavenger for all clues.'):format(count, total), true)
end, false)

local function canRun()
    return active and not stopped and not
        (Config.Diagnostics and Config.Diagnostics.Enabled and Config.Diagnostics.WorldPrompts == false)
end

CreateThread(function()
    while not stopped do
        if not canRun() then
            clearPrompt()
            for id in pairs(props) do deleteProp(id) end
            Wait(1250)
        else
            local ped = PlayerPedId()
            if not ped or ped == 0 or IsEntityDead(ped) then
                clearPrompt()
                Wait(750)
            else
                local here = GetEntityCoords(ped)
                local nearAny, nearest, nearestDistance = false, nil, math.huge
                for _, node in ipairs(cfg.Nodes or {}) do
                    local d = #(here - node.coords)
                    if d < spawnDistance + 12.0 then nearAny = true end
                    if not found[node.id] and d < nearestDistance then
                        nearest, nearestDistance = node, d
                    end
                end
                if nearAny and (not progressReady or GetGameTimer() - lastSync > 30000) then
                    syncProgress()
                end
                -- Client objects appear only after confirmed progress has loaded.
                if progressReady then
                    for _, node in ipairs(cfg.Nodes or {}) do
                        local d = #(here - node.coords)
                        if found[node.id] or d > spawnDistance then
                            deleteProp(node.id)
                        elseif d < spawnDistance then
                            spawnPresent(node)
                        end
                    end
                end
                local closeEnough = progressReady and nearest and not found[nearest.id]
                    and nearestDistance <= interactDistance
                if closeEnough and not collecting and not IsPedInAnyVehicle(ped, false) then
                    if not promptShown then
                        lib.showTextUI('[E] Collect ' .. tostring(nearest.label))
                        promptShown = true
                    end
                    if IsControlJustReleased(0, 38) then pickUp(nearest) end
                else
                    clearPrompt()
                end
                -- A visible fallback when the chosen DLC/custom prop isn't available.
                if progressReady and nearest and not found[nearest.id]
                    and nearestDistance < 18.0 and (v.MarkerFallback ~= false)
                    and (failedModels[nearest.id] or not props[nearest.id]) then
                    local p = nearest.coords
                    DrawMarker(2, p.x, p.y, p.z + 0.6, 0,0,0, 0,0,0,
                        0.25,0.25,0.25, 255,196,71,190, false,true,2,false,nil,nil,false)
                end
                Wait((nearestDistance < 18.0 and progressReady) and 0 or (nearAny and 250 or 850))
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    stopped = true
    clearPrompt()
    for id in pairs(props) do deleteProp(id) end
end)

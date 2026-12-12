-- HSC Winterfest / Operation Santa Chapters 1 & 2 - CLIENT
local cfg = Config.OperationSanta
if not cfg or cfg.Enabled == false then return end

local progress
local objectiveBlip
local renderedObjectiveId
local npcEntities = {}
local promptShowing = false
local busy = false
local lastStateError

local function message(text, kind)
    lib.notify({title = 'Operation Santa', description = text,
        type = kind or 'inform', duration = 5000})
end

local function currentStep()
    if not progress or not progress.ok then return nil end
    return cfg.Steps and cfg.Steps[progress.step]
end

local function stepPosition(step)
    if not step then return nil end
    if step.Npc then
        local npc = cfg.NPCs and cfg.NPCs[step.Npc]
        return npc and npc.Position
    end
    return cfg.Locations and cfg.Locations[step.Location]
end

local function request(name, ...)
    local args = {...}
    local ok, value = pcall(function()
        return lib.callback.await(name, false, table.unpack(args))
    end)
    if ok and type(value) == 'table' then return value end
    return {ok = false, message = 'Operation Santa server is unavailable. Check fxmanifest.lua and server logs.'}
end

local function removeBlip()
    if objectiveBlip and DoesBlipExist(objectiveBlip) then RemoveBlip(objectiveBlip) end
    objectiveBlip = nil
end

local function updateBlip()
    if cfg.ShowObjectiveBlip ~= true then
        renderedObjectiveId = nil
        removeBlip()
        return
    end
    local step = currentStep()
    local wantedId = step and not progress.blocked and step.Id or nil
    if wantedId == renderedObjectiveId and (not wantedId or (objectiveBlip and DoesBlipExist(objectiveBlip))) then
        return -- keep GPS route stable across periodic save/status refreshes
    end
    renderedObjectiveId = wantedId
    removeBlip()
    if not step or progress.blocked then return end
    local pos = stepPosition(step)
    if not pos then return end
    objectiveBlip = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(objectiveBlip, 1)
    SetBlipColour(objectiveBlip, 5)
    SetBlipScale(objectiveBlip, 0.88)
    SetBlipAsShortRange(objectiveBlip, false)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString('Operation Santa: ' .. step.Title)
    EndTextCommandSetBlipName(objectiveBlip)
    if cfg.AutoRoute then SetBlipRoute(objectiveBlip, true) end
end

local function refresh(showError)
    local result = request('hsc_winterfest:os:get')
    if not result.ok then
        if showError and lastStateError ~= result.message then message(result.message, 'error') end
        lastStateError = result.message
        progress = nil
    else
        lastStateError = nil
        progress = result
    end
    updateBlip()
    return result
end

local function submit(action, objectiveId, answer)
    if busy then return end
    busy = true
    local result = request('hsc_winterfest:os:advance', action, objectiveId, answer)
    if result.ok then
        message(result.message or 'Objective completed.', 'success')
        if result.state then progress = result.state updateBlip() else refresh(true) end
    else
        message(result.message or 'Could not update progress.', 'error')
        refresh(false)
    end
    busy = false
end

local function inspectStep(step)
    if busy or not step then return end
    if progress and progress.blocked then return message(progress.reason or 'Objective unavailable.', 'error') end
    if step.Type == 'puzzle' then
        local values = lib.inputDialog('Relay Keypad', {{
            type = 'input', label = 'Three-digit relay code',
            description = 'Order: crates, bells, ribbons (check your clue journal).',
            required = true, min = 3, max = 3, placeholder = '---',
        }})
        if values and values[1] then submit('interact', step.Id, tostring(values[1])) end
        return
    end

    local decision = lib.alertDialog({
        header = step.Title,
        content = step.Dialogue or step.Description,
        centered = true, cancel = true,
        labels = {confirm = step.Type == 'npc' and 'Continue conversation' or 'Collect evidence', cancel = 'Leave'},
    })
    if decision == 'confirm' then submit('interact', step.Id) end
end

local function setObjectiveWaypoint()
    local step = currentStep()
    if not step then return message('No current objective.', 'error') end
    if progress.blocked then return message(progress.reason or 'Required map is unavailable.', 'error') end
    local pos = stepPosition(step)
    if not pos then return message('Objective position is not configured.', 'error') end
    SetNewWaypoint(pos.x, pos.y)
    message('GPS waypoint set: ' .. step.Title)
end

local function openJournal()
    local options = {}
    if not progress or not progress.ok then
        options[#options + 1] = {title = 'Connection unavailable',
            description = 'Could not retrieve server progress; check your Qbox character and manifest.',
            icon = 'triangle-exclamation', disabled = true}
    elseif not progress.started then
        options[#options + 1] = {title = 'Start Chapter 1: Santa Has Disappeared',
            description = 'Meet Elara at Winterfest HQ and begin the investigation.',
            icon = 'play', onSelect = function() submit('start') end}
    elseif progress.finished then
        options[#options + 1] = {title = 'Chapters 1 and 2 completed',
            description = 'Rescue Santa (Chapter 3) will be added in a later update.',
            icon = 'check-circle', disabled = true}
    else
        local step = currentStep()
        if step then
            options[#options + 1] = {
                title = cfg.Chapters[step.Chapter].Title,
                description = step.Title .. ' — ' .. step.Description,
                icon = 'book-open', disabled = true,
            }
            if progress.blocked then
                options[#options + 1] = {title = 'Objective disabled: required map missing',
                    description = progress.reason or 'Map resource unavailable.',
                    icon = 'ban', disabled = true}
            else
                options[#options + 1] = {title = 'Set waypoint to objective', icon = 'map-pin',
                    description = step.Title, onSelect = setObjectiveWaypoint}
            end
        end
    end

    local notes = {}
    if progress and progress.ok then
        for index, step in ipairs(cfg.Steps) do
            if index < progress.step and step.Journal then
                notes[#notes + 1] = ('- **%s:** %s'):format(step.Title, step.Journal)
            end
        end
    end
    options[#options + 1] = {
        title = 'Evidence journal', icon = 'notebook-pen',
        description = ('%d evidence entries recorded'):format(#notes),
        onSelect = function()
            lib.alertDialog({header = 'Operation Santa Evidence',
                content = #notes > 0 and table.concat(notes, '\n') or 'No evidence recorded yet.',
                centered = true})
        end,
    }
    options[#options + 1] = {title = 'Refresh mission status', icon = 'rotate-cw',
        onSelect = function()
            local result = refresh(true)
            if result.ok then openJournal() end -- openJournal is not in lexical scope inside this closure? yes outer local function
        end}
    lib.registerContext({id = 'hsc_os_journal', title = 'Operation Santa — Investigation', options = options})
    lib.showContext('hsc_os_journal')
end

RegisterCommand(cfg.Command or 'wfos', function()
    refresh(true)
    openJournal()
end, false)
RegisterCommand('wfosgps', function() refresh(true) setObjectiveWaypoint() end, false)
RegisterCommand('wfosstatus', function()
    local result = refresh(true)
    if not result.ok then return end
    if not result.started then return message('Not started. Use /wfos.') end
    if result.finished then return message('Chapters 1 and 2 complete.', 'success') end
    local step = currentStep()
    message(step and (step.Title .. (result.blocked and (': ' .. (result.reason or 'disabled')) or '')) or 'Unknown objective.')
end, false)

RegisterNetEvent('hsc_winterfest:os:updated', function(text)
    if type(text) == 'string' and #text < 250 then message(text, 'inform') end
    CreateThread(function() Wait(250) refresh(false) end)
end)

local function loadModel(name)
    local hash = GetHashKey(name)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then return nil end
    RequestModel(hash)
    local deadline = GetGameTimer() + 4500
    while not HasModelLoaded(hash) and GetGameTimer() < deadline do Wait(50) end
    if not HasModelLoaded(hash) then return nil end
    return hash
end

local function spawnNpc(id, npc)
    local hash = loadModel(npc.Model)
    if not hash then
        print(('[HSC Operation Santa] Cannot load NPC model %s'):format(tostring(npc.Model)))
        return
    end
    local p = npc.Position
    local entity = CreatePed(4, hash, p.x, p.y, p.z - (tonumber(npc.GroundOffset) or 1.0), p.w or 0.0, false, false)
    if entity ~= 0 and DoesEntityExist(entity) then
        SetEntityAsMissionEntity(entity, true, true)
        SetEntityInvincible(entity, true)
        SetBlockingOfNonTemporaryEvents(entity, true)
        FreezeEntityPosition(entity, true)
        if npc.Scenario then TaskStartScenarioInPlace(entity, npc.Scenario, 0, true) end
        npcEntities[id] = entity
    end
    SetModelAsNoLongerNeeded(hash)
end

local function deleteNpc(id)
    local entity = npcEntities[id]
    if entity and DoesEntityExist(entity) then DeleteEntity(entity) end
    npcEntities[id] = nil
end

CreateThread(function()
    Wait(3000)
    refresh(false)
    while true do Wait(20000) refresh(false) end
end)

CreateThread(function()
    while true do
        local delay = 3000
        local ped = PlayerPedId()
        if ped and ped ~= 0 and DoesEntityExist(ped) then
            local here = GetEntityCoords(ped)
            for id, npc in pairs(cfg.NPCs or {}) do
                local p = npc.Position
                local dist = #(here - vector3(p.x, p.y, p.z))
                if not npcEntities[id] and dist < (cfg.NPCSpawnDistance or 85.0) then
                    spawnNpc(id, npc)
                elseif npcEntities[id] and dist > (cfg.NPCDespawnDistance or 120.0) then
                    deleteNpc(id)
                end
            end
        end
        Wait(delay)
    end
end)

CreateThread(function()
    while true do
        local sleep = 800
        local step = currentStep()
        if step and not progress.blocked and not IsPauseMenuActive() and not busy then
            local pos = stepPosition(step)
            if pos then
                local playerPos = GetEntityCoords(PlayerPedId())
                local dist = #(playerPos - vector3(pos.x, pos.y, pos.z))
                if dist < (cfg.MarkerDistance or 28.0) then
                    sleep = 0
                    DrawMarker(2, pos.x, pos.y, pos.z + 1.2, 0.0,0.0,0.0, 0.0,0.0,0.0,
                        0.32,0.32,0.32, 245,193,63,160, false,true,2,false,nil,nil,false)
                    if dist <= (cfg.InteractionDistance or 2.6) then
                        if not promptShowing then
                            lib.showTextUI('[E] Operation Santa — ' .. step.Title, {icon='gift'})
                            promptShowing = true
                        end
                        if IsControlJustReleased(0, 38) then
                            if promptShowing then lib.hideTextUI() promptShowing = false end
                            CreateThread(function() inspectStep(step) end)
                        end
                    end
                end
            end
        end
        if sleep > 0 and promptShowing then
            lib.hideTextUI()
            promptShowing = false
        end
        Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    if promptShowing then lib.hideTextUI() end
    removeBlip()
    for id in pairs(npcEntities) do deleteNpc(id) end
end)

print('[HSC Operation Santa] Chapters 1 and 2 client loaded. Use /wfos to begin.')

-- Resolve the objective from a fresh server snapshot, never from browser coordinates.
RegisterNUICallback('wfMission', function(data, cb)
    local state = refresh(false)
    if not state.ok then return cb(state) end
    local step = currentStep()
    if data.action == 'journal' then
        cb({ok=true})
        HSCWinterfestUIClose()
        return openJournal()
    end
    if data.action == 'gps' or data.action == 'interact' then
        if not step or state.blocked or step.Id ~= data.id then
            return cb({ok=false,message=state.reason or 'Objective changed. Refresh Operation Santa.'})
        end
        local pos = stepPosition(step)
        if not pos then return cb({ok=false,message='Position missing. Contact staff.'}) end
        if data.action == 'gps' then
            setObjectiveWaypoint()
            return cb({ok=true,message='Objective marked on GPS.'})
        end
        if busy or #(GetEntityCoords(PlayerPedId())-vector3(pos.x,pos.y,pos.z)) > cfg.InteractionDistance then
            return cb({ok=false,message='Move closer to the objective and try again.'})
        end
        cb({ok=true})
        HSCWinterfestUIClose()
        return inspectStep(step)
    end
    cb({ok=true, finished=state.finished, started=state.started, blocked=state.blocked,
        reason=state.reason, chapter=state.chapter, id=state.objectiveId,
        title=step and step.Title, description=step and step.Description})
end)

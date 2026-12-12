-- HSC Winterfest #15 • invisible-on-map secrets, visible props at discovered locations.
-- Core handles world [E] interactions and server submission. This module only
-- renders the current secret and offers a non-spoiler clue journal.
local cfg = Config.Activities and Config.Activities.Secrets
if not cfg or not cfg.Enabled then return end
local nodes = type(cfg.Nodes) == 'table' and cfg.Nodes or {}
if #nodes == 0 then
    print('[HSC Winterfest/Secrets] No clue nodes configured; module inactive.')
    return
end
local v = type(cfg.Visuals) == 'table' and cfg.Visuals or {}
local modelName = v.Model or 'xm3_prop_xm3_present_01a'
local spawnDistance = math.max(10.0, tonumber(v.SpawnDistance) or 42.0)
local removeDistance = math.max(spawnDistance + 10.0, tonumber(v.RemoveDistance) or 65.0)
local prop = nil
local propId = nil
local loading = false
local stopped = false
local failedModels = {}
local progress = { step = 1, done = {}, completed = false }
local ready, syncing = false, false
local lastSync = -999999

local defaultHints = {
    'Begin in Sandy Shores. A forgotten holiday card holds the first message.',
    'Listen for a brass bell near the airfield on the edge of town.',
    "A sealed postcard waits near the city's western streets.",
    'Travel north, where the redwoods meet the cold ocean air.'
}

local function notify(message, good)
    lib.notify({title='Winterfest Secrets', description=tostring(message),
        type=good and 'success' or 'inform', duration=6500})
end

local function deleteProp()
    if prop and DoesEntityExist(prop) then
        SetEntityAsMissionEntity(prop, true, true)
        DeleteEntity(prop)
    end
    prop, propId = nil, nil
end

local function syncProgress(force)
    if stopped or syncing then return ready end
    local now = GetGameTimer()
    if not force and ready and now - lastSync < 25000 then return true end
    if not force and now - lastSync < 4000 then return ready end
    syncing, lastSync = true, now
    local ok, response = pcall(lib.callback.await, 'hsc_winterfest:core:getActivity', false, 'Secrets')
    syncing = false
    if not ok or type(response) ~= 'table' or not response.ok then
        if not ready then print('[HSC Winterfest/Secrets] Progress unavailable; props deferred.') end
        return ready
    end
    local m = response.progress or {}
    progress = {
        step = math.max(1, math.floor(tonumber(m.step) or 1)),
        done = type(m.done) == 'table' and m.done or {},
        completed = m.completed == true,
        claimId = type(m.claimId) == 'string' and m.claimId or nil,
    }
    ready = true
    if progress.completed or not nodes[progress.step] or (propId and propId ~= nodes[progress.step].id) then
        deleteProp()
    end
    return true
end

local function spawnProp(node)
    -- The dedicated bell spawner provides the visible object for this secret.
    -- Keep core/client.lua's existing [E] interaction and server-side progress validation.
    if node.id == 'bell' and Config.WinterfestBellProp and Config.WinterfestBellProp.Enabled then return end
    if loading or prop or failedModels[node.id] or stopped or v.Enabled == false then return end
    loading = true
    local specified = node.secretModel or node.model or modelName
    local hash = type(specified) == 'number' and specified or GetHashKey(specified)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then
        failedModels[node.id] = true
        print(('[HSC Winterfest/Secrets] Model %s unavailable at %s; world E prompt still works.'):format(
            tostring(specified), tostring(node.id)))
        loading = false
        return
    end
    RequestModel(hash)
    local deadline = GetGameTimer() + 2500
    while not stopped and not HasModelLoaded(hash) and GetGameTimer() < deadline do Wait(25) end
    if stopped or not HasModelLoaded(hash) then
        SetModelAsNoLongerNeeded(hash)
        failedModels[node.id] = true
        loading = false
        return
    end
    local p = node.coords
    local ent = CreateObjectNoOffset(hash, p.x, p.y, p.z + (tonumber(node.secretOffsetZ) or 0.0),
        false, false, false)
    SetModelAsNoLongerNeeded(hash)
    if ent and ent ~= 0 then
        if node.secretPlaceOnGround ~= false then PlaceObjectOnGroundProperly(ent) end
        SetEntityHeading(ent, tonumber(node.secretHeading) or 0.0)
        SetEntityCollision(ent, false, false) -- do not trap players inside quest objects
        FreezeEntityPosition(ent, true)
        prop, propId = ent, node.id
    else
        failedModels[node.id] = true
    end
    loading = false
end

local function openJournal()
    if not syncProgress(true) then
        notify('The Winterfest server has not returned your clue progress.', false)
        return
    end
    local total, done = #nodes, math.min(#nodes, progress.step - 1)
    if progress.completed then done = total end
    local options = {
        {title=('Clues uncovered: %d/%d'):format(done,total), icon='book-open', disabled=true},
    }
    if progress.completed then
        options[#options+1] = {title='The hidden gift was found',
            description='Your four-step secret trail is complete.', icon='check', disabled=true}
        if progress.claimId then
            options[#options+1] = {title='HSC claim reference: '..progress.claimId,
                description='Open a Hotspot Creations support ticket. A 50% offer is issued manually after verification.',
                icon='ticket', onSelect=function()
                    if lib.setClipboard then lib.setClipboard(progress.claimId)
                        notify('Claim reference copied to clipboard.', true)
                    else notify('Your claim reference is '..progress.claimId, true) end
                end}
        end
    else
        local nextNode = nodes[progress.step]
        if nextNode then
            local hintOverrides = type(cfg.Hints) == 'table' and cfg.Hints or {}
            local hint = hintOverrides[nextNode.id] or defaultHints[progress.step] or
                'Search the region for an unusual winter gift.'
            options[#options+1] = {title=('Next clue: %s'):format(nextNode.label),
                description=hint, icon='search', disabled=true}
            options[#options+1] = {title='Find and inspect the object',
                description='Approach the hidden object and press E. No map marker is provided.',
                icon='map-pin', disabled=true}
        end
    end
    options[#options+1] = {title='Previous discoveries', icon='list', disabled=true}
    for i, node in ipairs(nodes) do
        if progress.done[node.id] then
            options[#options+1] = {title=('%d. %s'):format(i,node.label),
                description=node.detail or 'Discovered', icon='check', disabled=true}
        end
    end
    lib.registerContext({id='hsc_wf_secrets_journal', title='Winterfest • Secret Clue Journal',
        options=options})
    lib.showContext('hsc_wf_secrets_journal')
end

RegisterCommand('wfsecretjournal', openJournal, false)
RegisterCommand('wfsecretclaim', function()
    if not syncProgress(true) then return notify('Progress unavailable; try again.', false) end
    if progress.completed and progress.claimId then
        notify('Reference: '..progress.claimId..'. Open an HSC support ticket for manual verification.', true)
    else
        notify('Complete the hidden four-clue trail first. /wfsecretjournal shows your next hint.', false)
    end
end, false)

-- Refresh right after the shared core confirms any secret action.
-- This is also used if players interact with a module UI instead of world E.
RegisterNetEvent('hsc_winterfest:secrets:refresh', function()
    lastSync = -999999
    syncProgress(true)
end)

CreateThread(function()
    while not stopped do
        if v.Enabled == false then
            deleteProp()
            Wait(1300)
        else
            local ped = PlayerPedId()
            if ped == 0 or IsEntityDead(ped) then
                deleteProp()
                Wait(900)
            else
                local here = GetEntityCoords(ped)
                local nearestDistance = math.huge
                for _, n in ipairs(nodes) do
                    local d = #(here - n.coords)
                    if d < nearestDistance then nearestDistance = d end
                end
                if nearestDistance < removeDistance + 25.0 then syncProgress(false) end
                local node = ready and not progress.completed and nodes[progress.step] or nil
                local d = node and #(here - node.coords) or math.huge
                if prop and (not node or propId ~= node.id or d > removeDistance) then deleteProp() end
                if node and d < spawnDistance and not prop then spawnProp(node) end
                Wait(d < removeDistance and 350 or 1250)
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    stopped = true
    deleteProp()
end)

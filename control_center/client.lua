-- HSC Winterfest v0.6.48: decorative workstation + secure ox_lib menus.
local cfg = Config.ControlCenter or {}
if cfg.Enabled == false then return end

local entities = {}
local spawned = false
local activePrompt = nil
local stationCoords = {}

local function localToWorld(offset)
    local center = cfg.Center
    local a = math.rad(center.w or 0.0)
    local cosH, sinH = math.cos(a), math.sin(a)
    return vec3(
        center.x + offset.x*cosH + offset.y*sinH,
        center.y - offset.x*sinH + offset.y*cosH,
        center.z + offset.z
    )
end

local function requestModel(name)
    local hash = GetHashKey(name)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then
        print(('[HSC Control Centre] Missing prop: %s'):format(name))
        return nil
    end
    RequestModel(hash)
    local timeout = GetGameTimer() + 3500
    while not HasModelLoaded(hash) and GetGameTimer() < timeout do Wait(50) end
    if not HasModelLoaded(hash) then
        print(('[HSC Control Centre] Could not load prop: %s'):format(name))
        return nil
    end
    return hash
end

local function spawnProps()
    if spawned then return end
    spawned = true
    for _, info in ipairs(cfg.Props or {}) do
        local hash = requestModel(info.Model)
        if hash then
            local offset = info.Offset or vec3(0,0,0)
            local pos = localToWorld(offset)
            local ent = CreateObjectNoOffset(hash, pos.x, pos.y, pos.z, false, false, false)
            if ent and ent ~= 0 and DoesEntityExist(ent) then
                SetEntityHeading(ent, (cfg.Center.w or 0.0) + (tonumber(info.HeadingOffset) or 0.0))
                SetEntityCollision(ent, info.Collision == true, true)
                FreezeEntityPosition(ent, true)
                entities[#entities + 1] = ent
            else
                print('[HSC Control Centre] Failed to spawn ' .. info.Model)
            end
            SetModelAsNoLongerNeeded(hash)
        end
    end
    print(('[HSC Control Centre] Spawned %d props. Use E at a laptop.'):format(#entities))
end

local function clearProps()
    for _, entity in ipairs(entities) do
        if DoesEntityExist(entity) then DeleteEntity(entity) end
    end
    entities = {}
    spawned = false
end

local function notify(message, kind)
    lib.notify({ title = 'Winterfest Control Centre', description = message,
        type = kind or 'inform', duration = 6000 })
end
RegisterNetEvent('hsc_winterfest:controlcenter:feedback', notify)

local function dispatch(action, parameter)
    TriggerServerEvent('hsc_winterfest:controlcenter:action', action, parameter)
end

local function stopWithConfirmation(action, title)
    local selection = lib.alertDialog({ header = title, content = 'Stop the currently active show?',
        centered = true, cancel = true, labels = { confirm = 'Stop show' } })
    if selection == 'confirm' then dispatch(action) end
end

-- Laptop 2: Celebration Extras (self-contained ox_lib menu).
-- This replaces the removed wffireworks controller; it does not rely on
-- control_center/celebration_extras_menu.lua being present or loaded.
local EXTRAS_CB = 'hsc_winterfest:cc:celebrationExtras'
local EXTRAS_MENU = 'hsc_wf_cc_extras_main_v5'
local lastRequest = 0

local function extrasRequest(action, siteId, effect, done)
    -- ox_lib raises errors inside the callback runner when a server callback
    -- is not registered. Await it within a protected thread so the menu can
    -- display the error instead of leaving the screen stuck on Connecting.
    CreateThread(function()
        local ok, result = pcall(function()
            return lib.callback.await(EXTRAS_CB, false, action, siteId, effect)
        end)
        if not ok then
            done({
                ok = false,
                message = 'Laptop 2 server callback missing or failed. ' ..
                    'Check FXServer for [HSC Laptop2] Server callback ready. ' ..
                    'Details: ' .. tostring(result),
            })
            return
        end
        if type(result) ~= 'table' then
            done({ ok = false, message = 'Unexpected fireworks server response.' })
            return
        end
        done(result)
    end)
end

local function extrasAction(action, siteId, effect)
    extrasRequest(action, siteId, effect, function(result)
        notify(result.message or (result.ok and 'Done.' or 'You need to complete the previous objective first.'),
            result.ok and 'success' or 'error')
    end)
end

local function usableSites(sites)
    local result = {}
    for _, site in ipairs(sites or {}) do
        if site.enabled == true and type(site.id) == 'string' then
            result[#result + 1] = site
        end
    end
    return result
end

local function customErrorMenu(message)
    lib.registerContext({
        id = EXTRAS_MENU, title = 'Sandy Fireworks Manager',
        options = {
            { title = 'Unable to load fireworks', description = tostring(message),
              icon = 'triangle-alert', disabled = true },
            { title = 'Retry connection', icon = 'refresh-cw',
              onSelect = function()
                  TriggerEvent('hsc_winterfest:control_center:celebrationExtras:open')
              end },
        }
    })
    lib.showContext(EXTRAS_MENU)
    print('[HSC Laptop2] ' .. tostring(message))
end

local function showSites(sites)
    local options = {}
    for _, site in ipairs(sites or {}) do
        local reason = site.enabled and 'Available' or ('Disabled: ' .. tostring(site.reason or 'Unavailable'))
        options[#options + 1] = {
            title = site.label or site.id or 'Unnamed site',
            description = reason .. ' | Launchers: ' .. tostring(site.launchers or 0),
            icon = site.enabled and 'check-circle' or 'ban', disabled = true,
        }
    end
    if #options == 0 then options[1] = { title = 'No sites configured', disabled = true } end
    lib.registerContext({
        id = 'hsc_wf_cc_extras_sites_v4', title = 'Firework locations',
        menu = EXTRAS_MENU, options = options,
    })
    lib.showContext('hsc_wf_cc_extras_sites_v4')
end

local function chooseSite(sites)
    local options = {}
    for _, site in ipairs(sites or {}) do
        local siteId = site.id
        options[#options + 1] = {
            title = site.label or siteId or 'Unnamed site',
            description = site.enabled and ('Launchers: ' .. tostring(site.launchers or 0))
                or ('Disabled: ' .. tostring(site.reason or 'Missing map')),
            icon = 'rocket', disabled = not site.enabled,
            onSelect = function() extrasAction('start', siteId) end,
        }
    end
    if #options == 0 then options[1] = { title = 'No sites configured', disabled = true } end
    lib.registerContext({
        id = 'hsc_wf_cc_extras_choose_v4', title = 'Start fireworks at location',
        menu = EXTRAS_MENU, options = options,
    })
    lib.showContext('hsc_wf_cc_extras_choose_v4')
end

local function choosePreview(kind, sites)
    local selectSites = {}
    for _, site in ipairs(usableSites(sites)) do
        selectSites[#selectSites + 1] = {label = site.label or site.id, value = site.id}
    end
    if #selectSites == 0 then
        return notify('No available fireworks locations.', 'error')
    end
    local choices
    if kind == 'logo' then
        choices = {
            {label = 'HSC', value = 'HSC'},
            {label = 'Christmas tree', value = 'TREE'},
            {label = 'Star', value = 'STAR'},
            {label = 'Heart', value = 'HEART'},
        }
    else
        choices = {
            {label = 'Ring', value = 'ring'},
            {label = 'Chrysanthemum', value = 'chrysanthemum'},
            {label = 'Willow', value = 'willow'},
            {label = 'Comet', value = 'comet'},
            {label = 'Rainbow', value = 'rainbow'},
            {label = 'Strobe', value = 'strobe'},
            {label = 'Starburst', value = 'starburst'},
            {label = 'Trailburst', value = 'trailburst'},
            {label = 'Fountain', value = 'fountain'},
        }
    end
    local selection = lib.inputDialog(kind == 'logo' and 'Preview sky logo' or 'Preview fireworks', {
        {type = 'select', label = 'Location', required = true, options = selectSites},
        {type = 'select', label = kind == 'logo' and 'Logo' or 'Effect',
            required = true, options = choices},
    })
    if selection and selection[1] and selection[2] then
        extrasAction(kind, selection[1], selection[2])
    end
end

local function customReadyMenu(data)
    local sites = data.sites or {}
    local available = usableSites(sites)
    local status = data.status or {}
    local running = status.running == true and 'Running'
        or (status.running == false and 'Idle' or 'Unknown')
    lib.registerContext({
        id = EXTRAS_MENU, title = 'Sandy Fireworks Manager',
        options = {
            { title = 'Start a location', icon = 'rocket', disabled = #available == 0,
                description = 'Choose a Sandy fireworks location.',
                onSelect = function() chooseSite(sites) end },
            { title = 'Start all available locations', icon = 'play', disabled = #available == 0,
                description = 'Start fireworks across enabled Sandy sites.',
                onSelect = function() extrasAction('start', 'all') end },
            { title = 'Preview a firework', icon = 'sparkles', disabled = #available == 0,
                description = 'Ring, rainbow, willow, comet and other effects.',
                onSelect = function() choosePreview('preview', sites) end },
            { title = 'Preview a sky logo', icon = 'star', disabled = #available == 0,
                description = 'HSC, tree, star and heart.',
                onSelect = function() choosePreview('logo', sites) end },
            { title = 'Show map/site availability', icon = 'map',
                description = 'See available locations and missing-map reasons.',
                onSelect = function() showSites(sites) end },
            { title = 'Refresh status', icon = 'refresh-cw',
                description = 'Current show: ' .. running,
                onSelect = function()
                    TriggerEvent('hsc_winterfest:control_center:celebrationExtras:open')
                end },
            { title = 'Stop fireworks', icon = 'square',
                onSelect = function()
                    local result = lib.alertDialog({header = 'Stop Sandy fireworks?',
                        content = 'Stop the currently playing Celebration Extras show?',
                        centered = true, cancel = true})
                    if result == 'confirm' then extrasAction('stop') end
                end },
        }
    })
    lib.showContext(EXTRAS_MENU)
end

local function openCustomMenu()
    -- Always draw immediately. A missing server adapter must produce an error
    -- menu, never a silent failure or the obsolete missing-module warning.
    lastRequest = lastRequest + 1
    local serial = lastRequest
    local answered = false
    lib.registerContext({
        id = EXTRAS_MENU, title = 'Sandy Fireworks Manager',
        options = {
            { title = 'Connecting to fireworks controller...', icon = 'loader', disabled = true },
        },
    })
    lib.showContext(EXTRAS_MENU)
    print('[HSC Laptop2] Menu opened; querying Celebration Extras server...')
    extrasRequest('list', nil, nil, function(result)
        if serial ~= lastRequest or answered then return end
        answered = true
        if result.ok then
            customReadyMenu(result)
        else
            customErrorMenu(result.message or 'The server rejected the request.')
        end
    end)
    CreateThread(function()
        Wait(7000)
        if serial == lastRequest and not answered then
            answered = true
            customErrorMenu('Server callback timed out. Check control_center/celebration_extras_server.lua.')
        end
    end)
end

-- This event is kept for compatibility with previous adapter releases.
RegisterNetEvent('hsc_winterfest:control_center:celebrationExtras:open', openCustomMenu)
if Config.Testing and Config.Testing.Enabled == true then
RegisterCommand('wfcc2ping', function()
    print('[HSC Laptop2] control_center/client.lua direct menu v5 is loaded.')
    notify('Laptop 2 client script loaded (direct menu v5).', 'success')
end, false)
RegisterCommand('wfcc2test', function()
    openCustomMenu()
end, false)
print('[HSC Laptop2] QA commands available: wfcc2ping / wfcc2test')

end

local function openCelebrationMenu(status)
    local goal = math.max(0, status.goal or 0)
    local spirit = math.max(0, status.spirit or 0)
    lib.registerContext({
        id = 'hsc_wf_cc_celebration', title = 'Grand Celebration Control',
        options = {
            { title = status.celebrationActive and 'Celebration is ACTIVE' or 'Celebration is INACTIVE',
              description = ('Spirit %d/%d | Attendance cycle %d'):format(spirit, goal, status.celebrationCycle or 0),
              icon = 'star', disabled = true },
            { title = 'Start Grand Celebration', icon = 'play',
              description = 'Opens an attendance cycle; automatically plays fireworks when configured.',
              disabled = status.celebrationActive,
              onSelect = function() dispatch('celebration_start') end },
            { title = 'Replay Grand Celebration fireworks', icon = 'rocket',
              description = 'Plays current sequential show, without granting another attendance reward.',
              disabled = not status.celebrationActive,
              onSelect = function() dispatch('celebration_show') end },
            { title = 'Check celebration status in console', icon = 'circle-info',
              onSelect = function() dispatch('celebration_status') end },
            { title = 'Stop Grand Celebration', icon = 'square',
              description = 'Ends the celebration and closes the attendance cycle.',
              disabled = not status.celebrationActive,
              onSelect = function() stopWithConfirmation('celebration_stop', 'Stop Grand Celebration') end },
        }
    })
    lib.showContext('hsc_wf_cc_celebration')
end

local function openStation(id)
    if id ~= 'celebration' then
        return openCustomMenu()
    end
    local ok, status = pcall(function()
        return lib.callback.await('hsc_winterfest:controlcenter:get', false)
    end)
    if not ok or type(status) ~= 'table' then
        return notify('Cannot contact the control centre server.', 'error')
    end
    if not status.ok then return notify(status.message or 'Access denied.', 'error') end
    if id == 'celebration' then
        openCelebrationMenu(status)
    else
        openCustomMenu()
    end
end

for _, station in ipairs(cfg.Stations or {}) do
    stationCoords[#stationCoords + 1] = { id = station.Id, label = station.Label,
        pos = localToWorld(station.Offset) }
end

RegisterCommand('wfcontrol', function()
    local pos = GetEntityCoords(PlayerPedId())
    local best, closest = nil, math.huge
    for _, item in ipairs(stationCoords) do
        local distance = #(pos - item.pos)
        if distance < closest then best, closest = item, distance end
    end
    if best and closest <= (tonumber(cfg.InteractionDistance) or 2.0) + 0.8 then
        openStation(best.id)
    else
        notify('Stand by one of the two control laptops.', 'error')
    end
end, false)

CreateThread(function()
    while true do
        local sleep = 750
        local center = cfg.Center
        local pos = GetEntityCoords(PlayerPedId())
        local origin = vec3(center.x, center.y, center.z)
        local distance = #(pos - origin)
        if not spawned and distance < (tonumber(cfg.SpawnDistance) or 90.0) then spawnProps() end
        if spawned and distance > (tonumber(cfg.DespawnDistance) or 110.0) then clearProps() end

        local nearest, nearestDist = nil, math.huge
        if distance < 8.0 then
            for _, item in ipairs(stationCoords) do
                local d = #(pos - item.pos)
                if d < nearestDist then nearest, nearestDist = item, d end
            end
        end
        if nearest and nearestDist <= (tonumber(cfg.InteractionDistance) or 2.0) then
            sleep = 0
            if activePrompt ~= nearest.id then
                if activePrompt then lib.hideTextUI() end
                lib.showTextUI(('[E] %s'):format(nearest.label), { position = 'left-center', icon = 'laptop' })
                activePrompt = nearest.id
            end
            if IsControlJustReleased(0, 38) then
                lib.hideTextUI()
                activePrompt = nil
                openStation(nearest.id)
            end
        elseif activePrompt then
            lib.hideTextUI()
            activePrompt = nil
        end
        Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if activePrompt then lib.hideTextUI() end
    clearProps()
end)

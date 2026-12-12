-- Full dashboard NUI. Browser focus follows a visible acknowledgement.
-- The single-page UI must signal readiness BEFORE it can receive focus.
local showing = false
local nuiReady = false
local waitingForVisible = false
local pendingOpen = nil
local openSequence = 0
local runtimeFallback = false -- Per-client; can be switched without restarting the resource.
local currentView = 'overview'
local currentActivity = nil

local function disabled() return runtimeFallback or not Config.UI or not Config.UI.Enabled end
local function notify(message, ok)
    lib.notify({ title = 'HSC Winterfest', description = tostring(message or 'Request failed.'),
        type = ok and 'success' or 'error', duration = 4800 })
end
-- Some optional modules (including multi-course Racing) may omit the legacy
-- cfg.Nodes list. Never let that invalidate the whole Winterfest dashboard.
local warnedMissingNodes = {}
local function activityNodes(name, activity)
    if type(activity) ~= 'table' then return {} end
    if type(activity.Nodes) == 'table' then return activity.Nodes end
    if not warnedMissingNodes[name] then
        warnedMissingNodes[name] = true
        print(('[HSC Winterfest UI] Activity %s has no Nodes table; showing it without objectives. Check its module config/route loader.'):format(tostring(name)))
    end
    return {}
end

local function publicActivity(name)
    local cfg = type(name) == 'string' and Config.Activities[name]
    if cfg and cfg.Enabled and not cfg.Hidden then return cfg end
end
local function mapReason(name)
    local maps = GlobalState and GlobalState.hscWinterfestMapStatus
    local entry = maps and maps.activities and maps.activities[name]
    if entry and not entry.available then return entry.reason or 'Map unavailable. Try another activity.' end
end
local function location(name, cfg, node)
    if name == 'Fair' and node.game == 'wheel' and cfg.Wheel and cfg.Wheel.Enabled ~= false then
        return cfg.Wheel.Spawn and cfg.Wheel.Spawn.Coords or node.coords
    end
    return node.coords
end
local function catalog()
    local list = {}
    for name, cfg in pairs(Config.Activities or {}) do
        if cfg.Enabled and not cfg.Hidden then
            list[#list+1] = { key = name, number = cfg.Number, title = cfg.Title,
                description = cfg.Description, kind = cfg.Type, nodeCount = #activityNodes(name, cfg),
                maxPlays = cfg.MaxPlaysPerDay, maxToys = cfg.MaxToysPerDay,
            batchEnabled = not (name == 'Deliveries' and cfg.BatchDelivery and cfg.BatchDelivery.Enabled == false) }
        end
    end
    if Config.Charity.Enabled and Config.UI.ShowCharity ~= false then
        list[#list+1] = { key = 'Charity', number = 9, title = Config.Charity.Title,
            description = 'Make a difference, one donation at a time.', kind = 'charity' }
    end
    if Config.Advent.Enabled and Config.UI.ShowAdvent ~= false then
        list[#list+1] = { key = 'Advent', number = 10, title = 'Advent Calendar',
            description = 'Twenty-four doors, twenty-four days of holiday surprises.', kind = 'advent' }
    end
    table.sort(list, function(a,b) return (tonumber(a.number) or 9999) < (tonumber(b.number) or 9999) end)
    return list
end

-- Exposed read-only for the optional keyboard shortcut in client/main.lua.
-- Covers the opening handshake as well as a fully open dashboard.
HSCWinterfestUIIsOpen = function()
    return showing or pendingOpen ~= nil or waitingForVisible
end

HSCWinterfestUIClose = function()
    openSequence = openSequence + 1
    pendingOpen = nil
    waitingForVisible = false
    showing = false
    -- Always release focus, even if an earlier open was interrupted.
    SetNuiFocus(false, false)
    if nuiReady then SendNUIMessage({ type = 'close' }) end
end

-- Accept readiness only for a pending player request.
RegisterNUICallback('wfReady', function(_, cb)
    if not pendingOpen or disabled() then
        cb({ ok = false })
        return
    end
    nuiReady = true
    local requested = pendingOpen
    pendingOpen = nil
    showing = true
    waitingForVisible = true
    cb({ ok = true })
    local list = catalog()
    SendNUIMessage({ type = 'open', view = requested.view, activity = requested.activity,
        branding = {
            title = Config.UI.Title or 'WINTERFEST',
            subtitle = Config.UI.Subtitle or 'A San Andreas Christmas',
            season = Config.Season or tostring(Config.Advent.Year),
        },
        catalog = list, totalActivityCount = #list,
        tabs = Config.UI.Tabs, featured = Config.UI.Featured,
        maps = GlobalState and GlobalState.hscWinterfestMapStatus,
        mission = Config.OperationSanta and Config.OperationSanta.Enabled == true,
        guide = Config.WinterfestOnboarding and Config.WinterfestOnboarding.Guide,
        tutorial = Config.WinterfestOnboarding and Config.WinterfestOnboarding.Enabled == true,
        charityConfig = Config.Charity.Enabled and {
            presets = Config.Charity.CashPresets,
            stations = Config.Charity.DonationLocations,
            minimum = Config.Charity.MinCashDonation,
            maximum = Config.Charity.MaxCashDonation,
            items = Config.Charity.ItemDonations,
            milestones = Config.Charity.Milestones,
        } or nil,
        adventConfig = Config.Advent.Enabled and {
            startDay = Config.Advent.StartDay,
            endDay = Config.Advent.EndDay,
            shop = Config.Advent.Shop,
        } or nil,
    })
end)

RegisterNUICallback('wfVisible', function(_, cb)
    if showing and waitingForVisible and not disabled() then
        waitingForVisible = false
        -- The browser is now displaying the dashboard. Only NOW take focus.
        SetNuiFocus(true, true)
        cb({ ok = true })
    else
        cb({ ok = false })
    end
end)

HSCWinterfestUIOpen = function(view, activity)
    local tab = (view == 'activity' or view == 'charity') and 'activities' or view
    if Config.UI and Config.UI.Tabs and Config.UI.Tabs[tab] == false and view ~= 'overview' then return false end
    if view == 'activity' and not publicActivity(activity) then return false end
    if view == 'charity' and Config.UI and Config.UI.ShowCharity == false then return false end
    if view == 'advent' and Config.UI and Config.UI.ShowAdvent == false then return false end
    if disabled() or IsPauseMenuActive() then return false end
    if pendingOpen or showing then return true end
    currentView = view or 'overview'
    currentActivity = activity
    openSequence = openSequence + 1
    local thisOpen = openSequence
    pendingOpen = { view = currentView, activity = currentActivity }
    -- Ask the hidden page to acknowledge this request.
    SendNUIMessage({ type = 'prepare' })
    CreateThread(function()
        Wait(math.max(2500, tonumber(Config.UI.OpenAckTimeoutMs) or 8000))
        if thisOpen == openSequence and (pendingOpen or waitingForVisible) then
            HSCWinterfestUIClose()
            notify('The Winterfest dashboard did not respond. Check F8 for [HSC Winterfest UI] details.', false)
            print('[HSC Winterfest UI] Timeout waiting for single-page dashboard readiness. Focus released; no automatic ox_lib fallback.')
        end
    end)
    return true
end

RegisterNUICallback('wfLoadError', function(data, cb)
    local reason = type(data) == 'table' and tostring(data.reason or 'unknown') or 'unknown'
    print('[HSC Winterfest UI] Browser error: ' .. reason:sub(1,180))
    HSCWinterfestUIClose()
    notify('Christmas dashboard failed: ' .. reason:sub(1,120) .. '. Check F8.', false)
    cb({ ok = true })
end)

RegisterNUICallback('wfClose', function(_, cb)
    HSCWinterfestUIClose()
    cb({ ok = true })
end)

local function awaitSafe(name, ...)
    local ok, result = pcall(lib.callback.await, name, false, ...)
    if ok and result then return result end
    print(('[HSC Winterfest UI] Callback failed: %s / %s'):format(name, tostring(result)))
    return { ok = false, message = 'The server did not respond. Please try again.' }
end

local function getDashboard()
    local passport = awaitSafe('hsc_winterfest:core:getPassport')
    local advent = Config.Advent.Enabled and awaitSafe('hsc_winterfest:advent:server:getState') or nil
    local charity = Config.Charity.Enabled and awaitSafe('hsc_winterfest:charity:server:getState') or nil
    return { ok = passport and passport.ok == true, passport = passport,
        advent = advent, charity = charity }
end
RegisterNUICallback('wfDashboard', function(_, cb)
    CreateThread(function() cb(getDashboard()) end)
end)
RegisterNUICallback('wfActivity', function(data, cb)
    CreateThread(function()
        local name = data and data.name
        local cfg = publicActivity(name)
        if mapReason(name) then cb({ok=false,message=mapReason(name)}) return end
        if not cfg or not cfg.Enabled then cb({ ok = false, message = 'Activity not available.' }) return end
        local reply = awaitSafe('hsc_winterfest:core:getActivity', name)
        if not reply.ok then cb(reply) return end
        local nodes = {}
        for _, node in ipairs(activityNodes(name, cfg)) do
            if not (name == 'Fair' and node.game == 'snowball') and
                (name ~= 'Racing' or node._routeIndex == 1) then
                nodes[#nodes + 1] = { id = node.id, label = node.label, detail = node.detail,
                    game = node.game, prompt = WinterfestGetInputPrompt and WinterfestGetInputPrompt(name, node.id) or nil }
            end
        end
        reply.info = { key = name, number = cfg.Number, title = cfg.Title,
            description = cfg.Description, kind = cfg.Type, nodes = nodes,
            maxPlays = cfg.MaxPlaysPerDay, maxToys = cfg.MaxToysPerDay,
            batchEnabled = not (name == 'Deliveries' and cfg.BatchDelivery and cfg.BatchDelivery.Enabled == false) }
        cb(reply)
    end)
end)
local function resolve(data)
    if type(data) ~= 'table' then return end
    local name = data.name
    local cfg = publicActivity(name)
    if not cfg then return end
    for _,node in ipairs(activityNodes(name, cfg)) do
        if node.id == data.id and not (name == 'Fair' and node.game == 'snowball') then
            return cfg, node, location(name, cfg, node)
        end
    end
end
local function reject(cb, reason)
    cb({ok=false, message=reason or 'Objective unavailable. Reopen Activities and choose another.'})
end
RegisterNUICallback('wfWaypoint', function(data, cb)
    local name = type(data)=='table' and data.name
    if mapReason(name) then return reject(cb,mapReason(name)) end
    if name == 'Charity' and Config.Charity.Enabled and Config.UI.ShowCharity ~= false then
        local station = Config.Charity.DonationLocations[tonumber(data.id) or 0]
        if not station or not station.coords then return reject(cb) end
        SetNewWaypoint(station.coords.x,station.coords.y)
        return cb({ok=true,message='Route set to ' .. station.label .. '.'})
    end
    if name == 'Racing' and publicActivity(name) then
        if not WinterfestRacingNavigate or not WinterfestRacingNavigate() then
            return reject(cb, 'Choose a course in the race menu first.')
        end
        return cb({ok=true,message='Race route set.'})
    end
    local _,node,pos = resolve(data)
    if not pos then return reject(cb) end
    SetNewWaypoint(pos.x + 0.0,pos.y + 0.0)
    cb({ok=true,message='Route set to ' .. node.label .. '.'})
end)
RegisterNUICallback('wfCourses', function(_,cb)
    if not publicActivity('Racing') or not WinterfestRacingOpenMenu or mapReason('Racing') then
        return reject(cb,mapReason('Racing'))
    end
    cb({ok=true})
    HSCWinterfestUIClose()
    CreateThread(WinterfestRacingOpenMenu)
end)
RegisterNUICallback('wfAction', function(data, cb)
    local cfg,node,pos = resolve(data)
    if not pos or data.name == 'Racing' then return reject(cb) end
    local name, nodeId = data.name,node.id
    if mapReason(name) then return reject(cb,mapReason(name)) end
    local ped = PlayerPedId()
    if IsEntityDead(ped) then return reject(cb,'Recover before trying this activity.') end
    local radius = node.game == 'wheel' and cfg.Wheel and cfg.Wheel.ServerDistance or Config.ActivityServerDistance or 6
    if #(GetEntityCoords(ped) - vector3(pos.x,pos.y,pos.z)) > radius then
        return reject(cb, 'Too far away. Select GPS and travel to the objective first.')
    end
    HSCWinterfestUIClose() -- Frees keyboard for ox_lib progress / skill-check interfaces.
    cb({ ok = true })
    local sequence = openSequence
    CreateThread(function()
        local ok, err = pcall(WinterfestPerformActivity, name, nodeId)
        if not ok then
            print('[HSC Winterfest UI] Activity action error: ' .. tostring(err))
            notify('Unable to process that action. Check F8 for details.', false)
        end
        Wait(150)
        local isPhysicalWheel = name == 'Fair' and nodeId == 'wheel' and
            (not cfg.Wheel or cfg.Wheel.Enabled ~= false)
        if sequence == openSequence and not isPhysicalWheel and not showing and not disabled() then
            HSCWinterfestUIOpen('activity', name)
        end
    end)
end)

local function serverOperation(callbackName, args, cb)
    CreateThread(function()
        local reply = awaitSafe(callbackName, table.unpack(args))
        cb(reply)
        if reply and reply.message then notify(reply.message, reply.ok) end
    end)
end
RegisterNUICallback('wfClaimDoor', function(data, cb)
    if not Config.Advent.Enabled then cb({ok=false, message='Advent is disabled.'}) return end
    serverOperation('hsc_winterfest:advent:server:claim', { tonumber(data and data.day) }, cb)
end)
RegisterNUICallback('wfRedeem', function(data, cb)
    if not Config.Advent.Enabled then cb({ok=false, message='Advent is disabled.'}) return end
    serverOperation('hsc_winterfest:advent:server:redeem', { data and data.prizeId }, cb)
end)
RegisterNUICallback('wfDonateCash', function(data, cb)
    if not Config.Charity.Enabled then cb({ok=false, message='Charity is disabled.'}) return end
    serverOperation('hsc_winterfest:charity:server:donateCash', { tonumber(data and data.amount) }, cb)
end)
RegisterNUICallback('wfDonateItem', function(data, cb)
    if not Config.Charity.Enabled then cb({ok=false, message='Charity is disabled.'}) return end
    serverOperation('hsc_winterfest:charity:server:donateItem',
        { data and data.itemId, tonumber(data and data.quantity) }, cb)
end)

-- /wfui status, /wfui dashboard, /wfui fallback, /wfui reset.
-- 'fallback' and 'reset' are client-only; never change global server config.
RegisterCommand('wfui', function(_, args)
    local action = (args and args[1] or 'status'):lower()
    if action == 'fallback' or action == 'off' then
        runtimeFallback = true
        HSCWinterfestUIClose()
        notify('Using original ox_lib menus for this session.', true)
    elseif action == 'dashboard' or action == 'on' then
        if not Config.UI or not Config.UI.Enabled then
            return notify('Enable Config.UI.Enabled in shared/config.lua first.', false)
        end
        runtimeFallback = false
        notify('Christmas dashboard enabled for this session.', true)
    elseif action == 'reset' then
        runtimeFallback = true
        HSCWinterfestUIClose()
        SetNuiFocus(false, false)
        notify('Winterfest UI focus cleared. Original menus enabled.', true)
    else
        local summary = ('Full dashboard | NUI ready: %s | Enabled: %s | ox_lib fallback: %s | open: %s'):format(
            tostring(nuiReady), tostring(Config.UI and Config.UI.Enabled), tostring(runtimeFallback), tostring(showing))
        print('[HSC Winterfest UI] ' .. summary)
        lib.notify({ title = 'Winterfest UI Status', description = summary, type = 'inform' })
    end
end, false)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        HSCWinterfestUIClose()
        SetNuiFocus(false, false)
    end
end)

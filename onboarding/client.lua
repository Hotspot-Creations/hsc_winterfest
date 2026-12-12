-- HSC Winterfest V1.0.1 - join hint and NUI tutorial callbacks.
local cfg = Config.WinterfestOnboarding
if not cfg or not cfg.Enabled then return end

local hintedThisSession = false
local statusCache = nil

local function status()
    local ok, data = pcall(function()
        return lib.callback.await('hsc_winterfest:onboarding:status', false)
    end)
    if ok and type(data) == 'table' and data.ready then
        statusCache = data
        return data
    end
    return nil
end

local function maybeShowHint()
    if hintedThisSession or cfg.ShowJoinHint == false then return end
    if not NetworkIsSessionStarted() or not DoesEntityExist(PlayerPedId()) then return end
    local data = status()
    if not data then return end -- Character may still be loading.
    hintedThisSession = true
    if data.hintSeen then return end

    lib.notify({
        id = 'wf_welcome_hint',
        title = 'Winterfest is here!',
        description = 'Type /winterfest to open the Christmas menu. Your quick tour will start the first time you open it.',
        position = 'top-right',
        duration = 8500,
        type = 'inform',
        icon = 'gift',
    })
    TriggerServerEvent('hsc_winterfest:onboarding:seen', 'hint')
end

CreateThread(function()
    Wait(math.max(1000, tonumber(cfg.JoinDelayMs) or 12000))
    -- Wait up to 90 seconds for a selected Qbox character.
    for _ = 1, 18 do
        maybeShowHint()
        if hintedThisSession then break end
        Wait(5000)
    end
end)

AddEventHandler('QBCore:Client:OnPlayerLoaded', function()
    hintedThisSession = false
    CreateThread(function()
        Wait(5000)
        maybeShowHint()
    end)
end)

RegisterNUICallback('hscwf_tour_bootstrap', function(_, cb)
    local data = status()
    cb({
        enabled = true,
        ready = data ~= nil,
        tourSeen = (data ~= nil and data.tourSeen == true),
        autoOffer = cfg.AutoOfferTour ~= false,
    })
end)

RegisterNUICallback('hscwf_tour_finish', function(_, cb)
    if statusCache then statusCache.tourSeen = true end
    TriggerServerEvent('hsc_winterfest:onboarding:seen', 'tour')
    cb({ok = true})
end)

RegisterCommand('wftour', function()
    SendNUIMessage({action = 'hscwf:tour:force'})
    lib.notify({
        title = 'Winterfest Tour',
        description = 'Open /winterfest if the menu is closed. The tour will appear there.',
        duration = 5000,
        type = 'inform',
    })
end, false)

print('[HSC Winterfest] Tutorial client loaded. Command: /wftour')

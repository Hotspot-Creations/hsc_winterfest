-- HSC Winterfest / Charity (client)
if not Config.Charity.Enabled then return end
local cfg = Config.Charity

local openCharity

local function notify(message, ok)
    lib.notify({ title = cfg.Title, description = message, type = ok and 'success' or 'error' })
end

local function submitCash(amount)
    local response = lib.callback.await('hsc_winterfest:charity:server:donateCash', false, amount)
    notify((response and response.message) or 'Donation failed.', response and response.ok)
    if response and response.ok then openCharity() end
end

local function submitItem(name, quantity)
    local response = lib.callback.await('hsc_winterfest:charity:server:donateItem', false, name, quantity)
    notify((response and response.message) or 'Donation failed.', response and response.ok)
    if response and response.ok then openCharity() end
end

local function customCash()
    local input = lib.inputDialog('Custom Christmas Donation', {
        { type = 'number', label = 'Donation amount ($)', required = true, min = cfg.MinCashDonation, max = cfg.MaxCashDonation, default = cfg.MinCashDonation }
    })
    if input then submitCash(input[1]) end
end

local function itemsMenu()
    local options = {}
    for _, item in ipairs(cfg.ItemDonations) do
        local selected = item
        options[#options + 1] = {
            title = selected.label,
            description = ('%s community spirit per item (max %s per donation)'):format(selected.valuePerItem, selected.maxQuantity),
            icon = 'box',
            onSelect = function()
                local input = lib.inputDialog('Donate ' .. selected.label, {
                    { type = 'number', label = 'Quantity', required = true, min = 1, max = selected.maxQuantity, default = 1 }
                })
                if input then submitItem(selected.id, input[1]) end
            end
        }
    end
    lib.registerContext({ id = 'hsc_wf_charity_items', title = 'Donate Supplies', menu = 'hsc_wf_charity_main', options = options })
    lib.showContext('hsc_wf_charity_items')
end

openCharity = function()
    local status = lib.callback.await('hsc_winterfest:charity:server:getState', false)
    if not status or not status.ok then return notify((status and status.message) or 'Unable to load charity drive.', false) end
    local options = {
        {
            title = ('Community Spirit: %s / %s'):format(status.total, status.goal),
            description = ('Overall completion: %s%% | Your donations: %s'):format(status.percent, status.myTotal),
            progress = status.percent,
            icon = 'heart',
            disabled = true
        }
    }
    if status.nextMilestone then
        options[#options + 1] = {
            title = ('Next unlock: %s'):format(status.nextMilestone.name),
            description = ('At %s donated spirit'):format(status.nextMilestone.value),
            icon = 'star', disabled = true
        }
    else
        options[#options + 1] = { title = 'All community milestones unlocked!', icon = 'trophy', disabled = true }
    end

    if not status.canDonate then
        options[#options + 1] = { title = 'Visit a donation station to contribute', icon = 'location-dot', disabled = true }
    else
        if status.money then
            for _, amount in ipairs(cfg.CashPresets) do
                local donation = amount
                options[#options + 1] = {
                    title = ('Donate $%s'):format(donation),
                    icon = 'hand-holding-dollar',
                    onSelect = function() submitCash(donation) end
                }
            end
            options[#options + 1] = { title = 'Custom money donation', icon = 'coins', onSelect = customCash }
        end
        if status.inventory and #cfg.ItemDonations > 0 then
            options[#options + 1] = { title = 'Donate supplies', icon = 'box-open', onSelect = itemsMenu }
        end
        if not status.money and not status.inventory then
            options[#options + 1] = { title = 'No compatible money or inventory adapter running', disabled = true }
        end
    end

    if cfg.ShowLeaderboard and #status.leaderboard > 0 then
        options[#options + 1] = { title = 'Top Contributors', icon = 'ranking-star', disabled = true }
        for index, row in ipairs(status.leaderboard) do
            options[#options + 1] = { title = ('%s. %s'):format(index, row.name), description = ('%s donated spirit'):format(row.total), disabled = true }
        end
    end

    lib.registerContext({ id = 'hsc_wf_charity_main', title = cfg.Title, options = options })
    lib.showContext('hsc_wf_charity_main')
end

RegisterCommand(cfg.Command, function()
    if Config.UI and Config.UI.Enabled and HSCWinterfestUIOpen and HSCWinterfestUIOpen('charity') then
        return
    end
    openCharity()
end, false)

RegisterNetEvent('hsc_winterfest:charity:client:milestone', function(name, value)
    lib.notify({ title = 'Winterfest Community Milestone!',
        description = ('%s unlocked at %s donated spirit!'):format(name, value),
        type = 'success', duration = 9000 })
end)

RegisterNetEvent('hsc_winterfest:charity:client:totalChanged', function(_)
    -- Intentionally silent. /charity refreshes state; avoid notification spam.
end)

if not (Config.Diagnostics and Config.Diagnostics.Enabled and Config.Diagnostics.CharityStations == false) then
for _, station in ipairs(cfg.DonationLocations) do
    local point = lib.points.new({ coords = station.coords, distance = cfg.InteractDistance })
    function point:onEnter()
        lib.showTextUI(('[E] %s'):format(station.label or cfg.Title))
    end
    function point:onExit()
        lib.hideTextUI()
    end
    function point:nearby()
        if IsControlJustReleased(0, 38) then
            if not (Config.UI and Config.UI.Enabled and HSCWinterfestUIOpen and HSCWinterfestUIOpen('charity')) then openCharity() end
        end
    end
end
end

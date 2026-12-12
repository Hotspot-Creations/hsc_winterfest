-- HSC Winterfest / Charity (server)
if not Config.Charity.Enabled then return end
local cfg = Config.Charity

local busy = {}
local lastDonation = {}
local globalKey = 'charity:global:' .. cfg.SeasonKey
local state = nil

local function loadGlobal()
    local raw = GetResourceKvpString(globalKey)
    local data = raw and json.decode(raw) or nil
    if type(data) ~= 'table' then data = {} end
    data.total = math.max(0, math.floor(tonumber(data.total) or 0))
    data.leaderboard = type(data.leaderboard) == 'table' and data.leaderboard or {}
    data.reached = type(data.reached) == 'table' and data.reached or {}
    return data
end

local function saveGlobal()
    SetResourceKvp(globalKey, json.encode(state))
end

local function playerKey(source)
    local identifier = WinterfestBridge.GetPersistentId(source)
    if not identifier then return nil end
    return 'charity:player:' .. cfg.SeasonKey .. ':' .. identifier, identifier
end

local function loadPersonal(key)
    local raw = GetResourceKvpString(key)
    local data = raw and json.decode(raw) or nil
    if type(data) ~= 'table' then data = {} end
    return math.max(0, math.floor(tonumber(data.total) or 0))
end

local function isNearDonationStation(source)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return false end
    local playerCoords = GetEntityCoords(ped)
    for _, location in ipairs(cfg.DonationLocations) do
        if #(playerCoords - location.coords) <= cfg.MaxDonationDistance then return true end
    end
    return false
end

local function getNextMilestone()
    for _, milestone in ipairs(cfg.Milestones) do
        if state.total < milestone.value then return milestone end
    end
    return nil
end

local function getPublicLeaders()
    if not cfg.ShowLeaderboard then return {} end
    local leaders = {}
    for _, row in ipairs(state.leaderboard) do
        leaders[#leaders + 1] = { name = row.name, total = row.total }
    end
    return leaders
end

local function snapshot(source)
    local key = playerKey(source)
    if not key then return { ok = false, message = 'A Rockstar license identifier is required.' } end
    local finalGoal = cfg.Milestones[#cfg.Milestones] and cfg.Milestones[#cfg.Milestones].value or 1
    return {
        ok = true,
        title = cfg.Title,
        total = state.total,
        goal = finalGoal,
        percent = math.min(100, math.floor(state.total * 100 / finalGoal)),
        myTotal = loadPersonal(key),
        nextMilestone = getNextMilestone(),
        leaderboard = getPublicLeaders(),
        canDonate = isNearDonationStation(source),
        money = WinterfestBridge.HasMoney(),
        inventory = WinterfestBridge.HasInventory()
    }
end

local function reportError(message)
    return { ok = false, message = message }
end

local function updateLeaderboard(identifier, name, personalTotal)
    local updated = false
    for _, entry in ipairs(state.leaderboard) do
        if entry.identifier == identifier then
            entry.total = personalTotal
            entry.name = name
            updated = true
            break
        end
    end
    if not updated then
        state.leaderboard[#state.leaderboard + 1] = { identifier = identifier, name = name, total = personalTotal }
    end
    table.sort(state.leaderboard, function(a, b) return a.total > b.total end)
    while #state.leaderboard > cfg.LeaderboardSize do
        table.remove(state.leaderboard)
    end
end

local function addDonation(source, amount, kind)
    local key, identifier = playerKey(source)
    if not key then return reportError('A Rockstar license identifier is required.') end
    local personalTotal = loadPersonal(key) + amount
    state.total = state.total + amount
    SetResourceKvp(key, json.encode({ total = personalTotal }))
    updateLeaderboard(identifier, (GetPlayerName(source) or 'Anonymous'):sub(1, 48), personalTotal)

    local newlyReached = {}
    for _, milestone in ipairs(cfg.Milestones) do
        local index = tostring(milestone.value)
        if state.total >= milestone.value and not state.reached[index] then
            state.reached[index] = true
            newlyReached[#newlyReached + 1] = milestone
        end
    end
    saveGlobal()

    -- Future modules can listen for these SERVER-SIDE hooks. Client input
    -- cannot directly increment the server's community total.
    TriggerEvent('hsc_winterfest:charity:server:donationAccepted', source, amount, kind, personalTotal, state.total)
    TriggerClientEvent('hsc_winterfest:charity:client:totalChanged', -1, state.total)
    for _, milestone in ipairs(newlyReached) do
        TriggerClientEvent('hsc_winterfest:charity:client:milestone', -1, milestone.name, milestone.value)
        TriggerEvent('hsc_winterfest:charity:server:milestoneReached', milestone.value, milestone.name)
    end
    return { ok = true, message = ('Donation accepted! +%s community spirit.'):format(amount) }
end

local function guardedDonation(source, fn)
    if WinterfestPromptSandy then
        local available, reason = WinterfestPromptSandy.IsActivityAvailable('Charity')
        if not available then return reportError(reason) end
    end
    if busy[source] then return reportError('Your previous donation is still processing.') end
    if lastDonation[source] and os.time() - lastDonation[source] < cfg.DonationCooldownSeconds then
        return reportError('Please wait before donating again.')
    end
    if not isNearDonationStation(source) then return reportError('You must be at a Winterfest charity station to donate.') end
    busy[source] = true
    local ok, result = pcall(fn)
    busy[source] = nil
    if not ok then
        print(('[HSC Charity] Donation error for %s: %s'):format(source, tostring(result)))
        return reportError('Donation processing failed. Contact staff if funds or items were removed.')
    end
    if result and result.ok then lastDonation[source] = os.time() end
    return result
end

lib.callback.register('hsc_winterfest:charity:server:getState', function(source)
    return snapshot(source)
end)

lib.callback.register('hsc_winterfest:charity:server:donateCash', function(source, amount)
    return guardedDonation(source, function()
        if type(amount) ~= 'number' or amount ~= amount or amount == math.huge or amount % 1 ~= 0
            or amount < cfg.MinCashDonation or amount > cfg.MaxCashDonation then
            return reportError('Invalid donation amount.')
        end
        if not WinterfestBridge.HasMoney() then return reportError('No compatible money framework is available.') end
        if not WinterfestBridge.RemoveMoney(source, cfg.MoneyAccount, amount, 'Winterfest Charity Drive') then
            return reportError('Insufficient funds or payment denied.')
        end
        return addDonation(source, amount, 'money')
    end)
end)

lib.callback.register('hsc_winterfest:charity:server:donateItem', function(source, itemName, quantity)
    return guardedDonation(source, function()
        if type(itemName) ~= 'string' or type(quantity) ~= 'number' or quantity ~= quantity
            or quantity % 1 ~= 0 then return reportError('Invalid item donation.') end
        local allowed
        for _, entry in ipairs(cfg.ItemDonations) do
            if entry.id == itemName then allowed = entry break end
        end
        if not allowed or quantity < 1 or quantity > allowed.maxQuantity then
            return reportError('Item or quantity is not allowed.')
        end
        if not WinterfestBridge.HasInventory() then return reportError('No compatible inventory is available.') end
        if (WinterfestBridge.GetItemCount(source, allowed.id) or 0) < quantity then
            return reportError('You do not have enough items.')
        end
        local success = WinterfestBridge.RemoveItem(source, allowed.id, quantity)
        if not success then return reportError('Could not remove donated items.') end
        return addDonation(source, allowed.valuePerItem * quantity, 'item:' .. allowed.id)
    end)
end)

exports('GetCharityTotal', function()
    return state.total
end)

exports('GetPersonalCharityTotal', function(source)
    local key = playerKey(source)
    return key and loadPersonal(key) or 0
end)

RegisterCommand('wfcharitystatus', function(source)
    if source ~= 0 and not IsPlayerAceAllowed(source, 'winterfest.admin') then return end
    local nextGoal = getNextMilestone()
    local msg = ('[HSC Charity] Season %s total: %s, next milestone: %s')
        :format(cfg.SeasonKey, state.total, nextGoal and nextGoal.value or 'completed')
    print(msg)
    if source ~= 0 then TriggerClientEvent('ox_lib:notify', source, { title = cfg.Title, description = msg, type = 'inform' }) end
end, false)

AddEventHandler('playerDropped', function()
    busy[source] = nil
    lastDonation[source] = nil
end)

state = loadGlobal()

-- Charity counts toward the state-wide goal; cap daily charity spirit to
-- avoid a money-rich player single-handedly manufacturing the whole festival.
AddEventHandler('hsc_winterfest:charity:server:donationAccepted', function(src, amount)
    if type(src) ~= 'number' or type(amount) ~= 'number' then return end
    local key, _, state = Winterfest.Util.PlayerLoad(src)
    if not key then return end
    local date = os.date('!%Y-%m-%d')
    if state.charityDate ~= date then state.charityDate, state.charitySpirit = date, 0 end
    local remaining = math.max(0, 500 - (state.charitySpirit or 0))
    local points = math.min(remaining, math.max(0, math.floor(amount / 50)))
    if points <= 0 then return end
    state.charitySpirit = (state.charitySpirit or 0) + points
    Winterfest.Util.Award(state, points)
    Winterfest.Util.Save(key, state)
end)

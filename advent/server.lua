-- HSC Winterfest / Advent (server)
if not Config.Advent.Enabled then return end
local cfg = Config.Advent

local busy = {}

local function playerKey(source)
    local identifier = WinterfestBridge.GetPersistentId(source)
    if not identifier then return nil end
    return ('advent:%d:%s'):format(cfg.Year, identifier)
end

local function loadPlayer(source)
    local key = playerKey(source)
    if not key then return nil, nil end
    local raw = GetResourceKvpString(key)
    local data = raw and json.decode(raw) or nil
    if type(data) ~= 'table' then data = {} end
    data.claims = type(data.claims) == 'table' and data.claims or {}
    data.tickets = math.max(0, math.floor(tonumber(data.tickets) or 0))
    return key, data
end

local function savePlayer(key, data)
    SetResourceKvp(key, json.encode(data))
end

local function calendarToday()
    if cfg.DebugDay ~= nil then
        return cfg.DebugDay, true
    end
    local now = os.date('!*t', os.time() + (cfg.UtcOffsetHours * 3600))
    if now.year ~= cfg.Year or now.month ~= 12 then return 0, false end
    if now.day < cfg.StartDay or now.day > cfg.EndDay then return 0, false end
    return now.day, true
end

local function ticketReward(day)
    return cfg.BonusTickets[day] or cfg.DefaultTickets
end

local function errorResult(message)
    return { ok = false, message = message }
end

local function guarded(source, action)
    if WinterfestPromptSandy then
        local available, reason = WinterfestPromptSandy.IsActivityAvailable('Advent')
        if not available then return errorResult(reason) end
    end
    if busy[source] then return errorResult('A previous request is still processing.') end
    busy[source] = true
    local success, result = pcall(action)
    busy[source] = nil
    if not success then
        print(('[HSC Advent] Error for player %s: %s'):format(source, tostring(result)))
        return errorResult('Something went wrong. Please try again.')
    end
    return result
end

lib.callback.register('hsc_winterfest:advent:server:getState', function(source)
    local _, data = loadPlayer(source)
    if not data then return errorResult('A Rockstar license identifier is required.') end
    local day, active = calendarToday()
    return {
        ok = true,
        year = cfg.Year,
        day = day,
        active = active,
        claims = data.claims,
        tickets = data.tickets,
        canShop = WinterfestBridge.HasMoney(),
        catchUp = cfg.AllowCatchUp
    }
end)

lib.callback.register('hsc_winterfest:advent:server:claim', function(source, day)
    return guarded(source, function()
        if type(day) ~= 'number' or day % 1 ~= 0 or day < cfg.StartDay or day > cfg.EndDay then
            return errorResult('Invalid calendar door.')
        end
        local today, active = calendarToday()
        if not active then return errorResult(cfg.Text.notOpen) end
        if day > today or (not cfg.AllowCatchUp and day ~= today) then
            return errorResult(cfg.Text.locked)
        end
        local key, data = loadPlayer(source)
        if not data then return errorResult('A Rockstar license identifier is required.') end
        if data.claims[tostring(day)] then return errorResult(cfg.Text.claimed) end

        local cash = 0
        if cfg.EnableDailyCash then
            if not WinterfestBridge.HasMoney() then return errorResult(cfg.Text.noMoney) end
            cash = cfg.DailyCashAmount
            local success = WinterfestBridge.AddMoney(source, cfg.DailyCashAccount, cash, 'Winterfest Advent day ' .. day)
            if not success then return errorResult('Could not grant the daily cash prize.') end
        end

        local tickets = ticketReward(day)
        data.claims[tostring(day)] = true
        data.tickets = data.tickets + tickets
        savePlayer(key, data)
        TriggerEvent('hsc_winterfest:advent:server:doorClaimed', source, day, tickets)
        return { ok = true, message = ('Day %s opened! +%s Winterfest tickets%s.'):format(day, tickets,
            cash > 0 and (' and $' .. cash) or ''), tickets = data.tickets }
    end)
end)

lib.callback.register('hsc_winterfest:advent:server:redeem', function(source, prizeId)
    return guarded(source, function()
        if type(prizeId) ~= 'string' or #prizeId > 50 then return errorResult('Invalid prize.') end
        local prize
        for _, candidate in ipairs(cfg.Shop) do
            if candidate.id == prizeId then prize = candidate break end
        end
        if not prize then return errorResult('Unknown shop prize.') end
        if not WinterfestBridge.HasMoney() then return errorResult(cfg.Text.noMoney) end
        local key, data = loadPlayer(source)
        if not data then return errorResult('A Rockstar license identifier is required.') end
        if data.tickets < prize.tickets then return errorResult('Not enough Winterfest tickets.') end
        local success = WinterfestBridge.AddMoney(source, 'bank', prize.money, 'Winterfest Advent ticket redemption')
        if not success then return errorResult('Reward payment failed; no tickets were spent.') end
        data.tickets = data.tickets - prize.tickets
        savePlayer(key, data)
        TriggerEvent('hsc_winterfest:advent:server:prizeRedeemed', source, prize.id, prize.tickets)
        return { ok = true, message = ('Redeemed %s for %s tickets.'):format(prize.label, prize.tickets) }
    end)
end)

-- Server-only integration: other Winterfest modules award tickets through this
-- function, NEVER from a client-supplied amount. Existing KVP keys are preserved.
WinterfestAdvent = {}
function WinterfestAdvent.AddTickets(source, amount)
    if type(amount) ~= 'number' or amount % 1 ~= 0 or amount < 1 or amount > 1000 then return false end
    local key, data = loadPlayer(source)
    if not key then return false end
    data.tickets = data.tickets + amount
    savePlayer(key, data)
    return true
end
function WinterfestAdvent.GetTickets(source)
    local _, data = loadPlayer(source)
    return data and data.tickets or 0
end

-- Read-only integration exports for a later unified Winterfest Passport.
exports('GetAdventTickets', function(source)
    local _, data = loadPlayer(source)
    return data and data.tickets or 0
end)

exports('HasClaimedAdventDay', function(source, day)
    local _, data = loadPlayer(source)
    return data and data.claims[tostring(day)] == true or false
end)

AddEventHandler('playerDropped', function()
    busy[source] = nil
end)

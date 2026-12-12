-- HSC Winterfest #5 • physical Fair Lucky Wheel (SERVER authoritative).
-- All wheel code stays here, separate from core and the other fair minigames.
if not (Config.Activities and Config.Activities.Fair and Config.Activities.Fair.Enabled) then return end

local fair = Config.Activities.Fair
local wheel = fair.Wheel or {}
if wheel.Enabled == false then return end

local WHEEL_SECTORS = 20 -- GTA casino wheel has 20 slices.
local fallback = {
    { type = 'tickets', amount = 25 }, { type = 'tickets', amount = 40 },
    { type = 'money', amount = 250 }, { type = 'tickets', amount = 15 },
    { type = 'tickets', amount = 75 }, { type = 'nothing' },
    { type = 'tickets', amount = 25 }, { type = 'money', amount = 500 },
    { type = 'tickets', amount = 40 }, { type = 'tickets', amount = 25 },
    { type = 'money', amount = 1000 }, { type = 'tickets', amount = 50 },
    { type = 'tickets', amount = 25 }, { type = 'hsc_prize' },
    { type = 'money', amount = 250 }, { type = 'tickets', amount = 30 },
    { type = 'nothing' }, { type = 'tickets', amount = 100 },
    { type = 'money', amount = 500 }, { type = 'tickets', amount = 50 },
}
local defaultRanges = {
    { min = 1, max = 5, type = 'discount', value = 10, weight = 35 },
    { min = 6, max = 10, type = 'discount', value = 15, weight = 25 },
    { min = 11, max = 15, type = 'discount', value = 25, weight = 20 },
    { min = 50, max = 50, type = 'discount', value = 50, weight = 5 },
    -- High-value rewards are disabled until explicitly enabled and manually verified.
    { min = 100, max = 100, type = 'script', value = 'eligible', weight = 1, highValue = true },
    { min = 500, max = 500, type = 'bot', value = 'basic', weight = 1, highValue = true },
    { min = 1500, max = 1500, type = 'website', value = 'basic', weight = 1, highValue = true },
}
local hsc = wheel.HSC or {}
local season = tostring(Config.Season or Config.Advent.Year or '2026')
local claimsKey = 'wf:wheel:claims:' .. season
local wheelBusy = false
local spinSequence = 0
local perPlayerBusy = {}

local function load(key)
    local raw = GetResourceKvpString(key)
    if not raw then return {} end
    local ok, value = pcall(json.decode, raw)
    return ok and type(value) == 'table' and value or {}
end
local function save(key, value) SetResourceKvp(key, json.encode(value)) end
local function fail(message) return { ok = false, message = message } end
local function playerKey(src)
    local id = WinterfestBridge.GetPersistentId(src)
    return id and ('wf:wheel:player:' .. season .. ':' .. id) or nil, id
end
local function getNode()
    for _, n in ipairs(fair.Nodes or {}) do
        if n.id == 'wheel' then return n end
    end
    return nil
end
local function getPosition()
    local spawn = wheel.Spawn or {}
    if spawn.Coords then return spawn.Coords end
    local n = getNode()
    return n and n.coords
end
local function nearby(src)
    local ped = GetPlayerPed(src)
    local pos = getPosition()
    if not pos or not ped or ped == 0 then return false end
    local playerCoords = GetEntityCoords(ped)
    return playerCoords ~= nil and #(playerCoords - vector3(pos.x, pos.y, pos.z)) <=
        math.max(2.0, math.min(5.5, tonumber(wheel.ServerDistance) or 4.0))
end
local function numbers(value, min, max, default)
    value = tonumber(value)
    if not value or value ~= value then return default end
    return math.max(min, math.min(max, math.floor(value)))
end
local function segmentList()
    local configured = wheel.Segments or wheel.Prizes
    if type(configured) ~= 'table' or #configured < 1 then return fallback end
    local result = {}
    for i = 1, WHEEL_SECTORS do
        local candidate = configured[(i - 1) % #configured + 1]
        local kind = type(candidate) == 'table' and candidate.type or nil
        if kind == 'tickets' or kind == 'money' or kind == 'hsc_prize' or kind == 'nothing' then
            result[i] = candidate
        else
            -- Do not pretend we can grant an item, vehicle or multiplier without an adapter.
            result[i] = { type = 'tickets', amount = 25 }
        end
    end
    return result
end
local function chooseRange()
    local existing = load(claimsKey)
    local usedCodes = {}
    for _, claim in pairs(existing) do
        if claim and claim.code then usedCodes[claim.code] = (usedCodes[claim.code] or 0) + 1 end
    end
    local ranges = type(hsc.PrizeRanges) == 'table' and hsc.PrizeRanges or defaultRanges
    local choices, total = {}, 0
    for _, r in ipairs(ranges) do
        if type(r) == 'table' and type(r.min) == 'number' and type(r.max) == 'number' and
            r.max >= r.min and r.min >= 1 and r.max <= 9999 and
            (not r.highValue or hsc.HighValueEnabled == true) and
            ((r.type == 'discount' and type(r.value) == 'number' and r.value >= 1 and r.value <= 50) or
             (hsc.HighValueEnabled == true and (r.type == 'script' or r.type == 'bot' or r.type == 'website'))) then
            -- When users paste the old unweighted PrizeRanges, apply conservative weights.
            local high = r.type ~= 'discount'
            local fallbackWeight = high and 1 or (r.value == 50 and 5 or 15)
            local weight = numbers(r.weight, 0, 1000, fallbackWeight)
            local maxClaims = numbers(r.maxClaims, 1, 100000, high and 1 or 100000)
            local available = false
            for number = r.min, r.max do
                if (usedCodes[('%04d'):format(number)] or 0) < maxClaims then available = true break end
            end
            if weight > 0 and available then
                total = total + weight
                choices[#choices + 1] = { range = r, upper = total }
            end
        end
    end
    if total == 0 then return nil end
    local roll = math.random(1, total)
    for _, entry in ipairs(choices) do
        if roll <= entry.upper then
            local r = entry.range
            local limit = numbers(r.maxClaims, 1, 100000, (r.type ~= 'discount') and 1 or 100000)
            local eligible = {}
            for n = r.min, r.max do
                if (usedCodes[('%04d'):format(n)] or 0) < limit then
                    eligible[#eligible + 1] = n
                end
            end
            if #eligible > 0 then return eligible[math.random(1, #eligible)], r end
            return nil
        end
    end
end
local function prizeName(prize)
    if prize.type == 'tickets' then return ('%s Winterfest Tickets'):format(prize.amount) end
    if prize.type == 'money' then return ('$%s in-game cash'):format(prize.amount) end
    if prize.type == 'hsc_prize' then return 'HSC Mystery Prize' end
    return 'Better luck next spin!'
end
local function claimReference(claims)
    -- An identifier, NOT a secret or a redeemable coupon. HSC staff verify server records.
    for _ = 1, 30 do
        local ref = ('WF%s-%06d%06d'):format(season, math.random(0,999999), math.random(0,999999))
        if not claims[ref] then return ref end
    end
    return nil
end
local function getState(src)
    local key, license = playerKey(src)
    if not key then return nil end
    local data = load(key)
    data.windowStart = tonumber(data.windowStart) or 0
    data.spins = tonumber(data.spins) or 0
    local now = os.time()
    local seconds = numbers(wheel.CooldownHours, 1, 168, 24) * 3600
    if now - data.windowStart >= seconds or data.windowStart > now then
        data.windowStart = now
        data.spins = 0
    end
    return data, key, license, seconds
end

lib.callback.register('hsc_winterfest:fair:wheel:state', function(src)
    local data, _, _, seconds = getState(src)
    if not data then return fail('Rockstar license is required.') end
    local maxSpins = numbers(wheel.FreeSpins, 1, 12, 1)
    return { ok = true, remaining = math.max(0, maxSpins - data.spins),
        nextSpin = data.spins >= maxSpins and data.windowStart + seconds or nil,
        last = data.lastPrize }
end)

lib.callback.register('hsc_winterfest:fair:wheel:spin', function(src)
    if WinterfestPromptSandy then
        local available, reason = WinterfestPromptSandy.IsActivityAvailable('Fair')
        if not available then return fail(reason) end
    end
    if wheelBusy or perPlayerBusy[src] then return fail('The wheel is busy. Try again shortly.') end
    if not nearby(src) then return fail('Stand beside the Lucky Wheel to spin.') end
    local ped = GetPlayerPed(src)
    -- FiveM's IS_PED_IN_ANY_VEHICLE is client-only; proximity is enforced server-side.
    local data, key, license, seconds = getState(src)
    if not data then return fail('A Rockstar license is required.') end
    if data.spins >= numbers(wheel.FreeSpins, 1, 12, 1) then
        return fail(('Your free spins are used up. Next spin in %s minutes.'):format(
            math.ceil(math.max(0, data.windowStart + seconds - os.time()) / 60)))
    end
    wheelBusy = true
    perPlayerBusy[src] = true
    local ok, response = pcall(function()
        local list = segmentList()
        local segment = math.random(1, WHEEL_SECTORS)
        local prize = list[segment]
        local label = prizeName(prize)
        local claimRef, code
        -- Validate and commit server-side rewards; the client never chooses the outcome.
        if prize.type == 'tickets' then
            local amount = numbers(prize.amount, 1, 1000, 25)
            if not (WinterfestAdvent and WinterfestAdvent.AddTickets(src, amount)) then
                return fail('Ticket system unavailable; no spin used.')
            end
        elseif prize.type == 'money' then
            local amount = numbers(prize.amount, 1, 100000, 250)
            if not WinterfestBridge.AddMoney(src, 'bank', amount, 'Winterfest Lucky Wheel') then
                return fail('Cash payout unavailable; no spin used.')
            end
        elseif prize.type == 'hsc_prize' then
            if hsc.Enabled ~= false then
                local num, range = chooseRange()
                if num then
                    local claims = load(claimsKey)
                    local ref = claimReference(claims)
                    if not ref then return fail('Could not generate a claim reference; no spin used.') end
                    code, claimRef = ('%04d'):format(num), ref
                    claims[ref] = { license = license, code = code, type = range.type,
                        value = range.value, awarded = os.time(), redeemed = false,
                        -- Staff MUST validate with the official HSC server before fulfilling.
                        sourceServer = tostring(GetConvar('sv_hostname', 'Winterfest Server')):sub(1,80) }
                    save(claimsKey, claims)
                    label = ('HSC Prize #%s • %s'):format(code,
                        range.type == 'discount' and (tostring(range.value) .. '% off') or ('manual ' .. range.type .. ' claim'))
                else
                    local fallbackTickets = 25
                    if not (WinterfestAdvent and WinterfestAdvent.AddTickets(src, fallbackTickets)) then
                        return fail('No HSC prizes or tickets available; no spin used.')
                    end
                    label = 'HSC claims exhausted: 25 Winterfest Tickets'
                end
            else
                if not (WinterfestAdvent and WinterfestAdvent.AddTickets(src, 25)) then
                    return fail('Ticket system unavailable; no spin used.')
                end
                label = '25 Winterfest Tickets'
            end
        end
        data.spins = data.spins + 1
        data.lastPrize = { label = label, timestamp = os.time(), claimRef = claimRef, code = code }
        save(key, data)
        -- Reflect a successful physical spin in the existing Winterfest Passport.
        if Winterfest and Winterfest.Util then
            local passportKey, _, playerState = Winterfest.Util.PlayerLoad(src)
            if passportKey then
                local progress = Winterfest.Util.ModuleState(playerState, 'Fair')
                progress.done.wheel = true
                Winterfest.Util.Save(passportKey, playerState)
            end
        end
        spinSequence = spinSequence + 1
        local duration = numbers(wheel.SpinDurationMs, 4000, 14000, 9500)
        TriggerClientEvent('hsc_winterfest:fair:wheel:animate', -1,
            { sequence = spinSequence, segment = segment, duration = duration, pointerOffset = tonumber(wheel.PointerOffsetDegrees) or 0.0,
              label = label, player = src, claimRef = claimRef, code = code })
        -- The owner now reaches up before rotation begins. Keep the shared
        -- wheel locked through that short release delay and the full motion.
        -- Network jitter buffer prevents a second player overlapping the spin.
        local releaseDelay = math.max(150, math.min(600, tonumber(wheel.ReleaseDelayMs) or 500))
        SetTimeout(duration + releaseDelay + 1000, function() wheelBusy = false end)
        return { ok = true, duration = duration, segment = segment, label = label,
            claimRef = claimRef, code = code, message = 'Spin started!' }
    end)
    perPlayerBusy[src] = nil
    if not ok then
        wheelBusy = false
        print('[HSC Winterfest Wheel] ' .. tostring(response))
        return fail('Wheel error; check your server console.')
    end
    if not response.ok then wheelBusy = false end
    return response
end)

local function isAdmin(src)
    return src == 0 or IsPlayerAceAllowed(src, 'winterfest.admin')
end
local function printFor(src, msg)
    print('[HSC Winterfest Wheel] ' .. msg)
    if src ~= 0 then TriggerClientEvent('ox_lib:notify', src, { title = 'HSC Wheel Claims', description = msg, type = 'inform' }) end
end
RegisterCommand('wfwheelreset', function(src, args)
    if not isAdmin(src) then return end
    if not (Config.Testing and Config.Testing.Enabled) then
        return printFor(src, 'Testing is disabled. Enable Config.Testing.Enabled only on staging.')
    end
    local target = tonumber(args[1])
    if not target or target < 1 then return printFor(src, 'Usage: wfwheelreset PLAYER_ID') end
    local key = playerKey(target)
    if not key then return printFor(src, 'Player is not connected or has no license.') end
    local state = load(key)
    state.windowStart, state.spins = 0, 0
    save(key, state)
    printFor(src, ('Reset wheel cooldown for player %s.'):format(target))
end, false)

RegisterCommand('wfwheelclaim', function(src, args)
    if not isAdmin(src) then return end
    local ref = tostring(args[1] or '')
    if ref == '' then return printFor(src, 'Usage: wfwheelclaim REFERENCE') end
    local claim = load(claimsKey)[ref]
    if not claim then return printFor(src, 'Unknown reference; verify server/season.') end
    printFor(src, ('%s | code=%s | prize=%s:%s | license=%s | redeemed=%s'):format(
        ref, claim.code, claim.type, tostring(claim.value), claim.license, tostring(claim.redeemed)))
end, false)
RegisterCommand('wfwheelredeem', function(src, args)
    if not isAdmin(src) then return end
    local ref = tostring(args[1] or '')
    if ref == '' then return printFor(src, 'Usage: wfwheelredeem REFERENCE') end
    local claims = load(claimsKey)
    if not claims[ref] then return printFor(src, 'Unknown reference.') end
    if claims[ref].redeemed then return printFor(src, 'Already marked redeemed.') end
    claims[ref].redeemed, claims[ref].redeemedAt = true, os.time()
    save(claimsKey, claims)
    printFor(src, ref .. ' marked redeemed. Fulfillment is manual, not automatic.')
end, false)

AddEventHandler('playerDropped', function()
    perPlayerBusy[source] = nil
end)
print('[HSC Winterfest] Physical Lucky Wheel initialized (20 sectors, protected prizes).')

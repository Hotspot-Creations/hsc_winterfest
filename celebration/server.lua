-- HSC Winterfest v0.6.47: sequential firework timing + explicit runtime version diagnostics.
-- Does not alter global Spirit persistence, attendance payouts, or other activities.
local W = Winterfest
local U = W.Util
local fail, awardResult, global = U.Fail, U.AwardResult, U.Global
local cfg = Config.Activities.Celebration
local RUNTIME_VERSION = "0.6.47"

local showNonce = 0
local showRunning = false

local function clampInt(value, fallback, minimum, maximum)
    local n = tonumber(value)
    if not n or n ~= n then n = fallback end
    return math.max(minimum, math.min(maximum, math.floor(n)))
end

local function showSettings()
    local options = type(cfg.Show) == 'table' and cfg.Show or {}
    return {
        enabled = options.Enabled ~= false,
        automatic = options.AutoStart ~= false,
        countdown = clampInt(options.CountdownSeconds, 10, 0, 60),
        waves = clampInt(options.Waves, 6, 1, 15),
        interval = clampInt(options.WaveIntervalMs, 2200, 1000, 8000),
        -- Single-shot mode is the new default. Set LaunchMode='waves' for the old burst show.
        launchMode = (options.LaunchMode == 'waves' or options.Mode == 'external') and 'waves' or 'single',
        totalShots = clampInt(options.TotalShots, 60, 1, 180),
        shotInterval = clampInt(options.ShotIntervalMs, 1500, 250, 10000),
    }
end

local function describeRuntime()
    local opts = showSettings()
    local duration = opts.launchMode == 'single'
        and ((opts.totalShots - 1) * opts.shotInterval + 2500) / 1000
        or ((opts.waves - 1) * opts.interval) / 1000
    return ('version=%s | mode=%s | shots=%d | interval=%dms | show=%.1fs | countdown=%ds')
        :format(RUNTIME_VERSION, opts.launchMode, opts.totalShots, opts.shotInterval,
            duration, opts.countdown)
end

print('[HSC Winterfest Celebration] SERVER LOADED ' .. describeRuntime())

local function reply(src, message, kind)
    print('[HSC Winterfest Celebration] ' .. message)
    if src and src > 0 then
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Grand Christmas Celebration',
            description = message, type = kind or 'inform', duration = 8500
        })
    end
end

local function showValid(nonce)
    return nonce == showNonce and global.celebration.active == true
end

local function startShow(src)
    local opts = showSettings()
    if not opts.enabled then
        reply(src, 'The built-in finale show is disabled in config.', 'error')
        return false
    end
    if not global.celebration.active then
        reply(src, 'Start the celebration before playing the fireworks.', 'error')
        return false
    end
    if showRunning then
        reply(src, 'The countdown or fireworks show is already running. ' .. describeRuntime(), 'error')
        return false
    end

    showNonce = showNonce + 1
    local current = showNonce
    showRunning = true
    print('[HSC Winterfest Celebration] BEGIN ' .. describeRuntime()
        .. (' | id=%d'):format(current))
    local segments = opts.launchMode == 'single' and opts.totalShots or opts.waves
    TriggerClientEvent('hsc_winterfest:celebration:countdown', -1, opts.countdown, segments, opts.launchMode, current)

    CreateThread(function()
        if opts.countdown > 0 then Wait(opts.countdown * 1000) end
        if not showValid(current) then return end

        if opts.launchMode == 'single' then
            -- Exactly ONE network launch event at a time, for every nearby player.
            -- No per-platform burst loops overlap, even with 3 configured platforms.
            for shot = 1, opts.totalShots do
                if not showValid(current) then return end
                if shot == 1 or shot == opts.totalShots or shot % 10 == 0 then
                    print(('[HSC Winterfest Celebration] v%s shot %d/%d'):format(RUNTIME_VERSION, shot, opts.totalShots))
                end
                TriggerClientEvent('hsc_winterfest:celebration:shot', -1, shot, opts.totalShots, current)
                if shot < opts.totalShots then Wait(opts.shotInterval) end
            end
            Wait(2500) -- let the last firework render before announcing the end
        else
            -- Backwards-compatible original waves for custom external hooks.
            for wave = 1, opts.waves do
                if not showValid(current) then return end
                TriggerClientEvent('hsc_winterfest:celebration:wave', -1, wave, opts.waves)
                if wave < opts.waves then Wait(opts.interval) end
            end
        end
        if not showValid(current) then return end
        showRunning = false
        TriggerClientEvent('hsc_winterfest:celebration:showEnded', -1, current)
        print(('[HSC Winterfest Celebration] Fireworks finished; celebration cycle %d remains open for attendance.')
            :format(global.celebration.cycle or 0))
    end)

    if opts.launchMode == 'single' then
        local durationSeconds = math.floor(((opts.totalShots - 1) * opts.shotInterval + 2500) / 1000 + 0.5)
        reply(src, ('Fireworks scheduled: %ds countdown, %d separate shots over ~%ds.'):format(
            opts.countdown, opts.totalShots, durationSeconds), 'success')
    else
        reply(src, ('Fireworks scheduled: %ds countdown, %d waves.'):format(opts.countdown, opts.waves), 'success')
    end
    return true
end

local function processCelebration(src, name, activityCfg, m, state, node)
    if not global.celebration.active then return fail('The grand celebration has not started yet.') end
    local cycle = global.celebration.cycle or 0
    if cycle <= 0 then return fail('The celebration has not opened for attendance yet.') end
    if m.lastCycle == cycle then return fail('You already joined this celebration.') end
    m.lastCycle = cycle
    m.done['celebration_' .. cycle] = true
    return awardResult(state, activityCfg, activityCfg.Reward or 0,
        'Welcome to the Grand Winterfest Celebration!', 'fireworks')
end

W.Register('Celebration', 'celebration', processCelebration)

RegisterCommand('wfcelebrate', function(src, args)
    if src ~= 0 and not IsPlayerAceAllowed(src, 'winterfest.admin') then
        reply(src, 'You do not have permission to control the celebration.', 'error')
        return
    end
    local mode = tostring(args[1] or 'status'):lower()
    if mode == 'status' then
        reply(src, describeRuntime())
        reply(src, ('Community Spirit: %d/%d | active=%s | cycle=%d | show=%s'):format(
            global.spirit, tonumber(Config.SpiritGoal) or 0,
            tostring(global.celebration.active == true), global.celebration.cycle or 0,
            showRunning and 'running' or 'idle'))
    elseif mode == 'version' or mode == 'debug' then
        reply(src, describeRuntime())
    elseif mode == 'start' then
        if cfg.Enabled == false then return reply(src, 'Celebration activity is disabled.', 'error') end
        if global.celebration.active then
            return reply(src, 'Celebration is already active. Use /wfcelebrate show to replay the fireworks.', 'error')
        end
        if global.spirit < (tonumber(Config.SpiritGoal) or 0) and src ~= 0 then
            return reply(src, 'Community Spirit goal not reached. Server console can override.', 'error')
        end
        global.celebration.active = true
        global.celebration.cycle = (global.celebration.cycle or 0) + 1
        U.SaveGlobal()
        TriggerClientEvent('hsc_winterfest:core:celebrate', -1, true)
        reply(src, ('Celebration STARTED (cycle %d). Attendance is now open.'):format(global.celebration.cycle), 'success')
        if showSettings().automatic then startShow(src) end
    elseif mode == 'show' then
        startShow(src) -- Does not change attendance cycle or award rewards again.
    elseif mode == 'stop' then
        if not global.celebration.active then
            return reply(src, 'Celebration is already stopped.', 'error')
        end
        showNonce = showNonce + 1 -- Cancel pending countdown/waves.
        showRunning = false
        global.celebration.active = false
        U.SaveGlobal()
        TriggerClientEvent('hsc_winterfest:core:celebrate', -1, false)
        reply(src, 'Celebration STOPPED. Countdown and future fireworks cancelled.', 'success')
    else
        reply(src, 'Usage: wfcelebrate status | version | debug | start | show | stop', 'error')
    end
end, false)

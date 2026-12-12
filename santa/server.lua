-- Santa activity: owns registration and any Santa-specific behavior.
local W = Winterfest
W.Register('Santa', 'story', function(...) return W.Patterns.Story(...) end)

-- Santa-only QA tools; safe and ACE-gated.
local playerLoad, moduleState, save = W.Util.PlayerLoad, W.Util.ModuleState, W.Util.Save
-- DEVELOPMENT-ONLY Santa investigation tools. No rewards for skipped stages.
-- Enabled exclusively by BOTH Config.Testing.Enabled and winterfest.admin ACE.
local function qaMessage(src, message)
    print(('[HSC Winterfest QA] [%s] %s'):format(tostring(src), message))
    if src ~= 0 then
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Winterfest testing', description = message, type = 'inform', duration = 9500
        })
    end
end
RegisterCommand('wftest', function(src, args)
    if not (Config.Testing and Config.Testing.Enabled) then
        if src == 0 or IsPlayerAceAllowed(src, 'winterfest.admin') then
            qaMessage(src, 'QA commands disabled. Set Config.Testing.Enabled = true on a TEST server and restart HSC_Winterfest.')
        end
        return
    end
    if src == 0 then
        qaMessage(src, 'Use /wftest in-game as an ACE-authorized tester; this command acts on your character.')
        return
    end
    if not IsPlayerAceAllowed(src, 'winterfest.admin') then return end
    local activity = tostring(args[1] or ''):lower()
    local action = tostring(args[2] or 'status'):lower()
    if activity ~= 'santa' then
        return qaMessage(src, 'Usage: /wftest santa status | reset | step <1-8> | finale | tp')
    end
    local cfg = Config.Activities and Config.Activities.Santa
    if not cfg or not cfg.Enabled or not W.modules.Santa then
        return qaMessage(src, 'Operation Santa is disabled or not registered.')
    end
    local key, _, state = playerLoad(src)
    if not key then return qaMessage(src, 'Player license missing; progress unavailable.') end
    local m = moduleState(state, 'Santa')
    local maxStep = #cfg.Nodes
    local function showStatus()
        local step = math.min(maxStep, math.max(1, tonumber(m.step) or 1))
        local node = cfg.Nodes[step]
        qaMessage(src, ('Santa: %s | stage %d/%d: %s (%.1f, %.1f, %.1f). %s'):format(
            m.completed and 'COMPLETED' or 'IN PROGRESS', step, maxStep,
            node.label, node.coords.x, node.coords.y, node.coords.z,
            'Use /wftest santa tp to visit the objective.'))
    end
    if action == 'status' then
        showStatus()
    elseif action == 'reset' or action == 'start' or action == 'finale' or action == 'step' then
        local step = 1
        if action == 'finale' then step = maxStep
        elseif action == 'step' then
            step = tonumber(args[3])
            if not step or step ~= math.floor(step) or step < 1 or step > maxStep then
                return qaMessage(src, ('Usage: /wftest santa step <1-%d>'):format(maxStep))
            end
        end
        -- Mark earlier clues as tested, but do not award Spirit or tickets.
        -- This intentionally replaces the tester's saved Santa progress.
        state.modules.Santa = { step = step, completed = false, done = {} }
        for i = 1, step - 1 do
            state.modules.Santa.done[cfg.Nodes[i].id] = true
        end
        save(key, state)
        m = state.modules.Santa
        showStatus()
    elseif action == 'tp' then
        local step = math.min(maxStep, math.max(1, tonumber(m.step) or 1))
        local node = cfg.Nodes[step]
        TriggerClientEvent('hsc_winterfest:qa:teleportToSanta', src, node.id)
        qaMessage(src, 'Teleported to Santa objective: ' .. node.label .. '. Open /wfsanta, then Interact.')
    else
        qaMessage(src, 'Usage: /wftest santa status | reset | step <1-8> | finale | tp')
    end
end, false)

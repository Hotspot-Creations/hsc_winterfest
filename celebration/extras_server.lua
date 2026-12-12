-- HSC Winterfest additive celebration fireworks: server-authoritative cues.
-- Does not register /wfcelebrate or replace original celebration scripts.
local cfg = Config and Config.CelebrationExtras
if type(cfg) ~= 'table' then
    print('^1[HSC Celebration Extras] Missing celebration/extras_config.lua^7')
    return
end

local showToken = 0
local running = false
local selected = 'all'
local previewLast = 0

local function authorized(src)
    return src == 0 or IsPlayerAceAllowed(src, cfg.Ace or 'winterfest.admin')
end

local function respond(src, message)
    if src == 0 then
        print('[HSC Celebration Extras] ' .. message)
    else
        TriggerClientEvent('ox_lib:notify', src, {
            title='Winterfest Celebration', description=message, type='inform'
        })
    end
end

-- One available site must be configured AND satisfy its Prompt Sandy map rule.
-- This is a server-side gate, not just a UI label.
local function availableSite(site)
    if not site.Enabled or not site.Launchers or #site.Launchers == 0 then
        return false, 'Site disabled or has no launch positions.'
    end
    local bridge = WinterfestPromptSandy
    if bridge and bridge.IsFireworkSiteAvailable then
        return bridge.IsFireworkSiteAvailable(site.Id)
    end
    return true, nil -- optional bridge is not installed
end

local function validSite(id)
    local lastReason='No enabled firework site.'
    for _,site in ipairs(cfg.Sites or {}) do
        if id=='all' or site.Id==id then
            local ok,why=availableSite(site)
            if ok then return true,nil end
            lastReason=why or lastReason
        end
    end
    return false,lastReason
end

local function cue(id, step, token)
    -- For an 'all' show, broadcast ONLY the sites still valid right now.
    -- A removed/restarted map is rechecked on every fireworks cue.
    for _,site in ipairs(cfg.Sites or {}) do
        if id=='all' or site.Id==id then
            if availableSite(site) then
                TriggerClientEvent('hsc_winterfest:celebration:extras:cue', -1, {
                    site=site.Id,kind=step.Kind,effect=step.Effect,
                    pattern=step.Pattern,color=step.Color,token=token,
                })
            end
        end
    end
end

local function stopShow()
    if not running then return false, 'No extra fireworks show running.' end
    showToken = showToken + 1
    running = false
    TriggerClientEvent('hsc_winterfest:celebration:extras:stop', -1)
    return true, 'Extra fireworks cues stopped. Existing one-shot bursts may finish playing.'
end

local function startShow(id)
    id = id or 'all'
    if not cfg.Enabled then return false, 'Celebration extras are disabled.' end
    if running then return false, 'Extra fireworks show already running.' end
    local ok,why=validSite(id)
    if not ok then return false, 'Unavailable '..tostring(id)..': '..tostring(why) end
    showToken = showToken + 1
    local ticket = showToken
    selected = id
    running = true
    TriggerClientEvent('hsc_winterfest:celebration:extras:begin', -1, ticket)
    CreateThread(function()
        for _, step in ipairs(cfg.Sequence or {}) do
            if ticket ~= showToken then return end
            cue(id, step, ticket)
            Wait(math.max(100, math.min(10000, tonumber(step.Duration) or 1800)))
        end
        if ticket == showToken then
            running = false
            TriggerClientEvent('hsc_winterfest:celebration:extras:stop', -1)
        end
    end)
    return true, 'Extra fireworks show started at '..id..'.'
end

local effects = {starburst=true,trailburst=true,shotburst=true,fountain=true}
local kinds = {wave=true,fan=true,cross=true,spiral=true,fountains=true,finale=true,ring=true,comet=true,willow=true,chrysanthemum=true,strobe=true,rainbow=true}
local function preview(effect, site)
    if not cfg.Enabled then return false, 'Celebration extras are disabled.' end
    if running then return false, 'Stop the extra show before previewing.' end
    local ok,why=validSite(site)
    if not ok then return false, 'Site unavailable: '..tostring(why) end
    if not effects[effect] and not kinds[effect] then return false, 'Unknown effect.' end
    local now = GetGameTimer()
    if previewLast > 0 and now - previewLast < 1500 then return false, 'Preview cooldown.' end
    previewLast = now
    cue(site, {Kind=kinds[effect] and effect or 'wave',Effect=effects[effect] and effect or 'starburst',Color='gold'}, 0)
    return true, 'Preview: '..effect..' at '..site
end

local function previewLogo(pattern, site)
    if not cfg.Enabled then return false, 'Celebration extras are disabled.' end
    if running then return false, 'Stop the extra show before previewing.' end
    local ok,why=validSite(site)
    if not ok then return false, 'Site unavailable: '..tostring(why) end
    if not (WinterfestCelebrationPatterns and WinterfestCelebrationPatterns[pattern]) then
        return false, 'Unknown pattern. Try HSC, TREE, STAR, HEART.'
    end
    local now = GetGameTimer()
    if previewLast > 0 and now - previewLast < 1500 then return false, 'Preview cooldown.' end
    previewLast = now
    cue(site, {Kind='logo',Pattern=pattern,Color='white'}, 0)
    return true, 'Sky pattern '..pattern..' preview at '..site
end

RegisterCommand('wfceffects', function(src, args)
    if not authorized(src) then return respond(src, 'Staff permission required.') end
    local action = (args[1] or 'status'):lower()
    local id = args[2] or 'all'
    if action == 'status' then
        respond(src, ('Enabled: %s | Running: %s | Site: %s'):format(tostring(cfg.Enabled),tostring(running),selected))
    elseif action == 'sites' then
        local sites = {}
        for _,site in ipairs(cfg.Sites or {}) do
            local ok,why=availableSite(site)
            sites[#sites+1] = ('%s (%d launchers, %s%s)'):format(
                site.Id or '?', #(site.Launchers or {}),
                ok and 'enabled' or 'DISABLED',why and ': '..why or '')
        end
        respond(src, 'Configured sites: '..table.concat(sites, ', '))
    elseif action == 'start' then
        local _,msg = startShow(id)
        respond(src,msg)
    elseif action == 'stop' then
        local _,msg = stopShow()
        respond(src,msg)
    elseif action == 'preview' then
        local _,msg = preview((args[2] or 'starburst'):lower(),args[3] or 'all')
        respond(src,msg)
    elseif action == 'logo' then
        local _,msg = previewLogo((args[2] or 'HSC'):upper(),args[3] or 'all')
        respond(src,msg)
    else
        respond(src,'Use status, sites, start [site], stop, preview [effect/ring/comet/willow/chrysanthemum/strobe/rainbow] [site], logo [pattern] [site].')
    end
end,false)

-- Main controller may already emit this event from the old fireworks integration.
if cfg.ListenForExistingCelebrationHook then
    AddEventHandler('hsc_winterfest:fireworks:celebration', function(on)
        if on then startShow('all') else stopShow() end
    end)
end
-- Alternatively integrate these explicit events into the existing celebration/server.lua.
AddEventHandler('hsc_winterfest:celebration:extras:start', function(site)
    startShow(type(site) == 'string' and site or 'all')
end)
AddEventHandler('hsc_winterfest:celebration:extras:stop', function()
    stopShow()
end)

exports('StartCelebrationExtras',startShow)

-- Read-only status and preview exports for the Winterfest Control Center.
exports('GetCelebrationExtrasStatus', function()
    return {enabled=cfg.Enabled == true, running=running, selected=selected}
end)
exports('PreviewCelebrationExtras', preview)
exports('PreviewCelebrationLogo', previewLogo)

exports('StopCelebrationExtras',stopShow)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and running then stopShow() end
end)
print('[HSC Celebration Extras] Ready: /wfceffects; original /wfcelebrate untouched.')

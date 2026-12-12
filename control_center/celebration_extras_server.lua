-- HSC Winterfest Laptop 2 - Celebration Extras callback adapter v5.
-- This MUST load on the SERVER, AFTER celebration/extras_server.lua.
-- The callback is registered immediately; all other dependency checks happen
-- inside requests, ensuring missing config/exports cannot prevent registration.
local CALLBACK = 'hsc_winterfest:cc:celebrationExtras'
local RESOURCE = GetCurrentResourceName()
local allowedEffects = {
    starburst=true, trailburst=true, shotburst=true, fountain=true,
    ring=true, comet=true, willow=true, chrysanthemum=true,
    strobe=true, rainbow=true, wave=true, fan=true, cross=true,
    spiral=true, finale=true, fountains=true,
}
local allowedLogos = {HSC=true, TREE=true, STAR=true, HEART=true}

print('[HSC Laptop2] Loading server callback adapter v5: ' .. CALLBACK)

local function getCfg()
    return Config and Config.CelebrationExtras
end

local function getControl()
    return (Config and Config.ControlCenter) or {}
end

local function permitted(src)
    if type(src) ~= 'number' or src <= 0 then
        return false, 'Only in-game players can use the laptop.'
    end
    local cfg = getCfg()
    if type(cfg) ~= 'table' then
        return false, 'Celebration Extras configuration is missing.'
    end
    if cfg.Enabled == false then
        return false, 'Celebration Extras is disabled.'
    end
    if not IsPlayerAceAllowed(src, cfg.Ace or 'winterfest.admin') then
        return false, 'Staff permission required.'
    end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then
        return false, 'Player character unavailable.'
    end
    local playerPos = GetEntityCoords(ped)
    local ctrl = getControl()
    local center = ctrl.Center
    local maxDistance = (tonumber(ctrl.InteractionDistance) or 2.0) + 2.0
    local foundCustomStation = false
    if center and type(ctrl.Stations) == 'table' then
        local a = math.rad(center.w or 0.0)
        local c, s = math.cos(a), math.sin(a)
        for _, station in ipairs(ctrl.Stations) do
            if station.Id ~= 'celebration' and station.Offset then
                foundCustomStation = true
                local o = station.Offset
                local stationPos = vector3(
                    center.x + o.x*c + o.y*s,
                    center.y - o.x*s + o.y*c,
                    center.z + o.z
                )
                if #(playerPos - stationPos) <= maxDistance then return true end
            end
        end
    end
    if not foundCustomStation then
        local pos = center and vector3(center.x, center.y, center.z)
            or vector3(2069.3000, 3941.7925, 32.6615)
        if #(playerPos - pos) <= 6.0 then return true end
    end
    return false, 'Stand closer to the custom fireworks laptop.'
end

local function available(site)
    if site.Enabled ~= true then return false, 'Disabled in configuration.' end
    if type(site.Launchers) ~= 'table' or #site.Launchers == 0 then
        return false, 'No launch coordinates configured.'
    end
    if WinterfestPromptSandy and type(WinterfestPromptSandy.IsFireworkSiteAvailable) == 'function' then
        local ok, isAvailable, reason = pcall(WinterfestPromptSandy.IsFireworkSiteAvailable, site.Id)
        if not ok then return false, 'Prompt Sandy map bridge error.' end
        return isAvailable == true, reason
    end
    return true
end

local function findSite(siteId)
    local cfg = getCfg()
    for _, site in ipairs((cfg and cfg.Sites) or {}) do
        if site.Id == siteId then return site end
    end
    return nil
end

local function checkSite(siteId, allAllowed)
    if type(siteId) ~= 'string' or #siteId > 64 then
        return false, 'Invalid fireworks location.'
    end
    if allAllowed and siteId == 'all' then
        for _, site in ipairs(getCfg().Sites or {}) do
            if available(site) then return true end
        end
        return false, 'No available fireworks sites.'
    end
    local site = findSite(siteId)
    if not site then return false, 'Unknown fireworks location.' end
    return available(site)
end

local function engine(name, ...)
    local args = {...}
    local ok, success, message = pcall(function()
        if name == 'start' then return exports[RESOURCE]:StartCelebrationExtras(args[1]) end
        if name == 'stop' then return exports[RESOURCE]:StopCelebrationExtras() end
        if name == 'preview' then return exports[RESOURCE]:PreviewCelebrationExtras(args[1], args[2]) end
        if name == 'logo' then return exports[RESOURCE]:PreviewCelebrationLogo(args[1], args[2]) end
        return false, 'Unsupported action.'
    end)
    if not ok then
        print('^1[HSC Laptop2] Engine ' .. name .. ' error: ' .. tostring(success) .. '^7')
        return false, 'Celebration Extras engine export missing/failed; inspect celebration/extras_server.lua.'
    end
    return success == true, message or (success and 'Success.' or 'Action rejected.')
end

local function getStatus()
    local ok, data = pcall(function()
        return exports[RESOURCE]:GetCelebrationExtrasStatus()
    end)
    if ok and type(data) == 'table' then return data end
    return {enabled=getCfg().Enabled == true, running=nil, selected=nil}
end

local function handle(src, action, siteId, effect)
    local ok, reason = permitted(src)
    if not ok then return {ok=false, message=reason} end

    if action == 'list' or action == 'status' then
        local sites = {}
        for _, site in ipairs(getCfg().Sites or {}) do
            local canUse, why = available(site)
            sites[#sites+1] = {
                id=site.Id, label=site.Label or site.Id,
                enabled=canUse == true, reason=why,
                launchers=#(site.Launchers or {}),
            }
        end
        return {ok=true, sites=sites, status=getStatus()}
    end

    if action == 'stop' then
        local success, msg = engine('stop')
        return {ok=success, message=msg}
    end

    if action ~= 'start' and action ~= 'preview' and action ~= 'logo' then
        return {ok=false, message='Unknown action.'}
    end
    local canUse, why = checkSite(siteId, action == 'start')
    if not canUse then return {ok=false, message=why} end

    if action == 'start' then
        local success, msg = engine('start', siteId)
        return {ok=success, message=msg}
    end
    if action == 'preview' then
        if type(effect) ~= 'string' or not allowedEffects[effect] then
            return {ok=false, message='Unknown firework effect.'}
        end
        local success, msg = engine('preview', effect, siteId)
        return {ok=success, message=msg}
    end
    if type(effect) ~= 'string' or not allowedLogos[effect] then
        return {ok=false, message='Unknown sky logo.'}
    end
    local success, msg = engine('logo', effect, siteId)
    return {ok=success, message=msg}
end

-- Register FIRST: if dependencies have an issue, the client sees a useful
-- response instead of ox_lib's "callback does not exist" error.
if not lib or not lib.callback or type(lib.callback.register) ~= 'function' then
    print('^1[HSC Laptop2] Cannot register callback: ox_lib not initialized on server.^7')
else
    lib.callback.register(CALLBACK, function(src, action, siteId, effect)
        local ok, result = pcall(handle, src, action, siteId, effect)
        if not ok then
            print('^1[HSC Laptop2] Callback error: ' .. tostring(result) .. '^7')
            return {ok=false, message='Server error; check FXServer console.'}
        end
        return result
    end)
    print('[HSC Laptop2] Server callback ready: ' .. CALLBACK)
end

-- Run in the FXServer console to verify this server file is really running.
RegisterCommand('wfcc2server', function(src)
    if src ~= 0 and not IsPlayerAceAllowed(src, 'winterfest.admin') then return end
    local cfg = getCfg()
    print(('[HSC Laptop2] Adapter v5 ACTIVE | Resource: %s | Extras config: %s | Sites: %d')
        :format(RESOURCE, tostring(type(cfg) == 'table'),
            cfg and type(cfg.Sites) == 'table' and #cfg.Sites or 0))
end, false)

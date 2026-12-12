-- HSC Winterfest V1.0.1 - tiny per-character tutorial persistence.
-- Uses FiveM resource KVP; no SQL tables or extra resource required.
local cfg = Config.WinterfestOnboarding
if not cfg or not cfg.Enabled then return end

local function getIdentifier(src)
    if GetResourceState('qbx_core') == 'started' then
        local ok, player = pcall(function() return exports.qbx_core:GetPlayer(src) end)
        -- Wait for a fully selected character rather than persisting to a
        -- temporary license key during the multicharacter screen.
        if not ok or type(player) ~= 'table' then return nil end
        local pd = player.PlayerData
        if not pd or not pd.citizenid then return nil end
        return 'char_' .. tostring(pd.citizenid)
    end
    local license = GetPlayerIdentifierByType(src, 'license')
    if license then return 'license_' .. license end
    return nil
end

local function keyFor(src, kind)
    local identifier = getIdentifier(src)
    if not identifier then return nil end
    return ('wf_tour_v%d_%s_%s'):format(tonumber(cfg.Version) or 1, identifier, kind)
end

lib.callback.register('hsc_winterfest:onboarding:status', function(src)
    local hintKey, tourKey = keyFor(src, 'hint'), keyFor(src, 'tour')
    if not hintKey or not tourKey then
        return {ready = false, hintSeen = true, tourSeen = true}
    end
    return {
        ready = true,
        hintSeen = GetResourceKvpInt(hintKey) == 1,
        tourSeen = GetResourceKvpInt(tourKey) == 1,
    }
end)

RegisterNetEvent('hsc_winterfest:onboarding:seen', function(kind)
    local src = source
    if kind ~= 'hint' and kind ~= 'tour' then return end
    local key = keyFor(src, kind)
    if key then SetResourceKvpInt(key, 1) end
end)

print('[HSC Winterfest] Optional V1.0.1 tutorial persistence ready.')

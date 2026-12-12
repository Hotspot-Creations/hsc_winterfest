-- HSC Winterfest #15 • Hidden Clues & one-time HSC manual discount claim.
-- This is an HSC claim REFERENCE, not a usable coupon. It never distributes credentials.
local W = Winterfest
local U = W.Util
local global, season = U.Global, U.Season

local function onComplete(src, name, cfg, m, state)
    local _, license = U.PlayerKey(src)
    -- Existing season saves keep their original reference. Never issue a second one.
    if not m.claimId then
        local ref
        for attempt = 1, 120 do
            local candidate = ('HSC-WF-%s-%06d'):format(season, math.random(0, 999999))
            if not global.claims[candidate] then ref = candidate break end
        end
        if not ref then return U.Fail('Claim references are temporarily unavailable. Contact HSC support.') end
        m.claimId = ref
        global.claims[ref] = {
            license = license, name = GetPlayerName(src) or 'Unknown',
            claimed = os.time(), verified = false
        }
        U.SaveGlobal()
    end
    return U.AwardResult(state, cfg, (cfg.Reward or 0) + (cfg.CompletionReward or 0),
        'Hidden HSC gift found! Reference: ' .. m.claimId ..
        '. Open a ticket with Hotspot Creations to REQUEST the 50% discount. ' ..
        'The offer is verified and issued manually; this is not a coupon code.', 'secret')
end

W.Register('Secrets', 'story', function(src, name, cfg, m, state, node, idx, reply)
    local response = W.Patterns.Story(src, name, cfg, m, state, node, idx, reply, onComplete)
    -- This is a scavenger-style secret: a clue should not reveal the next coordinate.
    -- Owners may opt back into the legacy GPS progression with RevealGPS = true.
    if response and response.ok and cfg.RevealGPS ~= true then response.waypoint = nil end
    return response
end)

-- Manual review/redemption command. Console or winterfest.admin ACE only.
-- NEVER redeem a real promo code automatically or put one in shared/config.lua.
RegisterCommand('wfclaim', function(src, args)
    if src ~= 0 and not IsPlayerAceAllowed(src, 'winterfest.admin') then return end
    local verifying = args[1] == 'verify'
    local ref = verifying and args[2] or args[1]
    local row = type(ref) == 'string' and global.claims[ref] or nil
    if not row then
        print('[HSC Winterfest] Claim not found. Usage: wfclaim <reference> OR wfclaim verify <reference>')
        return
    end
    if verifying then
        if row.verified then
            print('[HSC Winterfest] Claim already marked redeemed: ' .. ref)
            return
        end
        row.verified, row.verifiedAt = true, os.time()
        U.SaveGlobal()
        print('[HSC Winterfest] Claim MARKED REDEEMED: ' .. ref)
    end
    print(('[HSC Winterfest] Claim %s | %s | %s | verified=%s'):format(
        ref, row.name or 'Unknown', row.license or 'Unknown', tostring(row.verified)))
end, false)

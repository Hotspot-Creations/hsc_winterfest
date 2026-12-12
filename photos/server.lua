-- HSC Winterfest #13: Photo Journal server validation.
-- Reuses core activity KVP, collection rewards and spirit->ticket conversion.
local W, U = Winterfest, Winterfest.Util
local sessions = {}
local function fail(message) return U.Fail(message) end
local function eligible(src, cfg, nodeId)
    if not cfg or not cfg.Enabled then return nil, fail('Photo Challenge is disabled.') end
    if type(nodeId) ~= 'string' or #nodeId > 40 then return nil, fail('Invalid photo location.') end
    local node = U.NodeById(cfg, nodeId)
    if not node then return nil, fail('Unknown photo location.') end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil, fail('Character unavailable.') end
    if GetEntityHealth(ped) <= 0 then return nil, fail('You cannot take a photo while incapacitated.') end
    local here = GetEntityCoords(ped)
    if not here or #(here - node.coords) > (Config.ActivityServerDistance or 6.0) then
        return nil, fail('Move closer to the photo location.')
    end
    local _, _, state = U.PlayerLoad(src)
    if not state then return nil, fail('A Rockstar license identifier is required.') end
    local progress = U.ModuleState(state, 'Photos')
    if progress.done[nodeId] then return nil, fail('This photo is already in your journal.') end
    return node, nil
end

lib.callback.register('hsc_winterfest:photos:begin', function(src, nodeId)
    local cfg = Config.Activities and Config.Activities.Photos
    local node, err = eligible(src, cfg, nodeId)
    if not node then return err end
    local token = ('%d:%d:%d'):format(src, os.time(), math.random(100000, 999999))
    sessions[src] = { token = token, nodeId = nodeId, began = os.time() }
    return { ok = true, token = token, label = node.label }
end)

RegisterNetEvent('hsc_winterfest:photos:cancel', function(token)
    local src = source
    if sessions[src] and sessions[src].token == token then sessions[src] = nil end
end)

W.Register('Photos', 'collect', function(src, module, cfg, m, state, node, idx, reply)
    local session = sessions[src]
    if not session or session.nodeId ~= node.id or session.token ~= reply then
        return fail('Open the photo camera and capture this location first.')
    end
    -- No real image analysis is performed. A valid photo session and proximity are verified.
    if os.time() - session.began > 110 then
        sessions[src] = nil
        return fail('Your camera session expired. Try taking the photo again.')
    end
    if os.time() - session.began < 2 then
        return fail('Keep the camera open long enough to frame the shot.')
    end
    sessions[src] = nil
    return W.Patterns.Collection(src, module, cfg, m, state, node, 'photo')
end)

AddEventHandler('playerDropped', function() sessions[source] = nil end)

vec4 = function(x,y,z,w) return {x=x,y=y,z=z,w=w} end
vector4 = vec4
-- Standalone MOCK TESTS for server Lua only; run with:
--   texlua tests/mock_server_tests.lua
-- These do not replace a real FiveM/Qbox integration test.

local root = arg[0]:match('^(.*)/tests/') or '.'
local database, snapshots, callbacks, bank = {}, {}, {}, { [1] = 2000, [2] = 2000 }
local nextId = 0

json = {
    encode = function(value)
        nextId = nextId + 1
        local id = tostring(nextId)
        snapshots[id] = value
        return id
    end,
    decode = function(raw)
        return snapshots[raw]
    end
}
GetResourceKvpString = function(key) return database[key] end
SetResourceKvp = function(key, value) database[key] = value end
GetPlayerIdentifierByType = function(source) return 'license:test' .. tostring(source) end
GetResourceState = function(resource)
    if resource == 'qbx_core' or resource == 'ox_inventory' then return 'started' end
    return 'missing'
end
GetPlayerPed = function(source) return source end
local Vec = {}
Vec.__index = Vec
Vec.__sub = function(a, b) return setmetatable({ x = a.x-b.x, y = a.y-b.y, z = a.z-b.z }, Vec) end
Vec.__len = function(v) return math.sqrt(v.x*v.x + v.y*v.y + v.z*v.z) end
vec3 = function(x,y,z) return setmetatable({ x=x, y=y, z=z }, Vec) end
GetEntityCoords = function(ped)
    return ped == 1 and Config.Charity.DonationLocations[1].coords or vec3(100,100,100)
end
GetPlayerName = function(source) return 'Mock Player ' .. source end
TriggerClientEvent = function() end
TriggerEvent = function() end
RegisterNetEvent = function() end
AddEventHandler = function() end
RegisterCommand = function() end
IsPlayerAceAllowed = function() return true end
lib = { callback = { register = function(name, callback) callbacks[name] = callback end } }
local itemCount = { [1] = {water=10, bread=10} }
exports = {
    qbx_core = {
        AddMoney = function(_, source, account, amount) bank[source] = bank[source] + amount return true end,
        RemoveMoney = function(_, source, account, amount)
            if bank[source] < amount then return false end
            bank[source] = bank[source] - amount return true
        end
    },
    ox_inventory = {
        GetItemCount = function(_, source, item) return (itemCount[source] or {})[item] or 0 end,
        RemoveItem = function(_, source, item, quantity)
            local inv = itemCount[source] or {}
            if (inv[item] or 0) < quantity then return false end
            inv[item] = inv[item] - quantity
            return true
        end
    }
}

local registeredExports = {}
setmetatable(exports, { __call = function(_, name, callback) registeredExports[name] = callback end })

local function check(condition, label)
    assert(condition, 'FAILED: ' .. label)
    print('PASS  ' .. label)
end

-- Advent: claim guard, duplicate guard, shop payment.
dofile(root .. '/shared/config.lua')
dofile(root .. '/bridge/server.lua')
Config.Advent.DebugDay = 1
dofile(root .. '/advent/server.lua')
local claim = callbacks['hsc_winterfest:advent:server:claim']
local redeem = callbacks['hsc_winterfest:advent:server:redeem']
check(claim(1, 1).ok, 'Advent day 1 claim accepted')
check(not claim(1, 1).ok, 'Duplicate Advent claim rejected')
check(not claim(1, 2).ok, 'Future Advent day rejected')
check(not claim(1, 0).ok, 'Invalid door rejected')
check(callbacks['hsc_winterfest:advent:server:getState'](1).tickets == 25, 'Tickets persisted')
Config.Advent.Shop[1].tickets = 25 -- just for the mock redemption test
check(redeem(1, 'cash500').ok, 'Advent shop redemption accepted')
check(not redeem(1, 'cash500').ok, 'Redemption rejected when tickets insufficient')

-- Charity: real balance deduction, position checks, item removal and milestone.
-- both module configs already initialized
Config.Charity.DonationCooldownSeconds = 0
Config.Charity.Milestones[1].value = 120
dofile(root .. '/charity/server.lua')
local donateCash = callbacks['hsc_winterfest:charity:server:donateCash']
local donateItem = callbacks['hsc_winterfest:charity:server:donateItem']
check(donateCash(1, 100).ok, 'Nearby money donation accepted')
check(bank[1] == 2400, 'Qbox balance updated by Advent prize and charity donation')
check(not donateCash(2, 100).ok, 'Remote donation rejected by distance')
check(not donateCash(1, -1).ok, 'Negative cash donation rejected')
check(donateItem(1, 'water', 2).ok, 'Whitelisted item donation accepted')
check(itemCount[1].water == 8, 'Donated items removed from inventory')
check(not donateItem(1, 'goldbar', 2).ok, 'Non-whitelisted item rejected')
local status = callbacks['hsc_winterfest:charity:server:getState'](1)
check(status.total == 140, 'Community value accumulated')
check(status.myTotal == 140, 'Personal contribution accumulated')
check(status.nextMilestone and status.nextMilestone.value == 20000, 'First charity milestone unlocked')
check(registeredExports.GetAdventTickets(1) == 0, 'Unified resource exposes Advent tickets')
check(registeredExports.HasClaimedAdventDay(1, 1), 'Unified resource exposes Advent claims')
check(registeredExports.GetCharityTotal() == 140, 'Unified resource exposes charity total')
check(registeredExports.GetPersonalCharityTotal(1) == 140, 'Unified resource exposes personal total')
print('Mock unified-resource tests passed. Real FiveM deployment testing remains necessary.')

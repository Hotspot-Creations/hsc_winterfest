-- Run: texlua tests/mock_bridge_tests.lua
-- Verifies adapter contracts with simulated exports, NOT a live FiveM server.
local root = arg[0]:match('^(.*)/tests/') or '.'
local online = {}
local funds = { bank = 1000, cash = 250 }
local items = { bread = 8, water = 5 }
local commands = {}

GetResourceState = function(name) return online[name] and 'started' or 'missing' end
GetPlayerIdentifierByType = function() return 'license:test' end
RegisterCommand = function(name, fn) commands[name] = fn end
IsPlayerAceAllowed = function() return true end
TriggerClientEvent = function() end

local function removeMoney(account, amount)
    if funds[account] < amount then return false end
    funds[account] = funds[account] - amount
    return true
end
local function addMoney(account, amount)
    funds[account] = funds[account] + amount
    return true
end
local function removeItem(item, count)
    if (items[item] or 0) < count then return false end
    items[item] = items[item] - count
    return true
end

exports = {
    qbx_core = {
        GetMoney = function(_, _, account) return funds[account] end,
        AddMoney = function(_, _, account, amount) return addMoney(account, amount) end,
        RemoveMoney = function(_, _, account, amount) return removeMoney(account, amount) end,
    },
    ox_inventory = {
        GetItemCount = function(_, _, item) return items[item] or 0 end,
        RemoveItem = function(_, _, item, count) return removeItem(item, count) end,
    },
    ['qb-inventory'] = {
        GetItemCount = function(_, _, item) return items[item] or 0 end,
        RemoveItem = function(_, _, item, count) return removeItem(item, count) end,
    }
}
local qbPlayer = {
    Functions = {
        GetMoney = function(account) return funds[account] end,
        AddMoney = function(account, amount) return addMoney(account, amount) end,
        RemoveMoney = function(account, amount) return removeMoney(account, amount) end,
    }
}
exports['qb-core'] = { GetCoreObject = function() return {
    Functions = { GetPlayer = function() return qbPlayer end }
} end }
local esxPlayer = {
    getMoney = function() return funds.cash end,
    getAccount = function(account) return { money = funds[account] } end,
    addMoney = function(amount) addMoney('cash', amount) end, -- older ESX may return nil
    removeMoney = function(amount) removeMoney('cash', amount) end,
    addAccountMoney = function(account, amount) addMoney(account, amount) end,
    removeAccountMoney = function(account, amount) removeMoney(account, amount) end,
    getInventoryItem = function(item) return { count = items[item] or 0 } end,
    removeInventoryItem = function(item, count) removeItem(item, count) end
}
exports['es_extended'] = { getSharedObject = function() return {
    GetPlayerFromId = function() return esxPlayer end
} end }

Config = { Bridge = { Framework = 'auto', Inventory = 'auto' } }
dofile(root .. '/bridge/server.lua')
local b = WinterfestBridge
local function expect(condition, message)
    assert(condition, 'FAIL: ' .. message)
    print('PASS  ' .. message)
end

-- Qbox takes priority over compatibility qb-core; ox_inventory over qb-inventory.
online.qbx_core, online['qb-core'], online.es_extended = true, true, true
online.ox_inventory, online['qb-inventory'] = true, true
expect(b.GetFramework() == 'qbox', 'Qbox auto-priority when QBCore shim is present')
expect(b.GetInventory() == 'ox_inventory', 'ox_inventory auto-priority')
expect(b.GetPersistentId(1) == 'license:test', 'Preexisting save identity preserved')
expect(b.AddMoney(1, 'bank', 100), 'Qbox AddMoney')
expect(b.GetMoney(1, 'bank') == 1100, 'Qbox GetMoney')
expect(b.RemoveMoney(1, 'bank', 400), 'Qbox RemoveMoney')
expect(not b.RemoveMoney(1, 'bank', 10000), 'Qbox insufficient funds blocked')
expect(not b.AddMoney(1, 'bank', -10), 'Negative payout blocked')
expect(not b.AddMoney(1, 'bank', 1.25), 'Fractional payout blocked')
expect(b.RemoveItem(1, 'bread', 2), 'ox_inventory RemoveItem')
expect(b.GetItemCount(1, 'bread') == 6, 'ox_inventory GetItemCount')
expect(not b.RemoveItem(1, 'bread', 50), 'Inventory overdraw blocked')

-- Change running resources; adapter checks current state when called.
online.qbx_core, online.ox_inventory = false, false
expect(b.GetFramework() == 'qbcore', 'QBCore fallback')
expect(b.GetInventory() == 'qb-inventory', 'qb-inventory fallback')
expect(b.AddMoney(1, 'cash', 25), 'QBCore AddMoney')
expect(b.RemoveMoney(1, 'cash', 15), 'QBCore RemoveMoney')
expect(b.RemoveItem(1, 'water', 1), 'qb-inventory RemoveItem')

online['qb-core'], online['qb-inventory'] = false, false
expect(b.GetFramework() == 'esx', 'ESX fallback')
expect(b.GetInventory() == 'esx', 'ESX default inventory fallback')
expect(b.GetMoney(1, 'cash') == 260, 'ESX cash mapping')
expect(b.AddMoney(1, 'bank', 80), 'ESX bank credit with nil return')
expect(b.RemoveMoney(1, 'bank', 50), 'ESX bank debit with nil return')
expect(b.RemoveMoney(1, 'cash', 5), 'ESX cash debit with nil return')
expect(b.RemoveItem(1, 'water', 1), 'ESX item deduction with nil return')

-- Explicit selection never silently switches to a different running framework.
Config.Bridge.Framework = 'qbox'
Config.Bridge.Inventory = 'ox_inventory'
expect(b.GetFramework() == 'standalone', 'Explicit unavailable Qbox does not fall back')
expect(b.GetInventory() == 'none', 'Explicit unavailable inventory does not fall back')
expect(not b.HasMoney() and not b.HasInventory(), 'No paid actions available without adapters')

Config.Bridge.Framework, Config.Bridge.Inventory = 'auto', 'auto'
online.es_extended = false
expect(b.GetFramework() == 'standalone', 'Standalone detected')
expect(b.GetInventory() == 'none', 'Standalone has no inventory by default')
expect(not b.AddMoney(1, 'bank', 100), 'Standalone currency payout rejected')
expect(not b.RemoveItem(1, 'bread', 1), 'Standalone item deduction rejected')
print('Bridge adapter mock tests passed. Live server tests are still required.')

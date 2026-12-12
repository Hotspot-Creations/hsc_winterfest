-- HSC Winterfest: central server-only framework and inventory adapter.
-- All gameplay modules should use WinterfestBridge rather than direct exports.
WinterfestBridge = {}
local Bridge = WinterfestBridge

local function running(name) return GetResourceState(name) == 'started' end
local function selected(key)
    local value = Config.Bridge and Config.Bridge[key] or 'auto'
    return type(value) == 'string' and value:lower() or 'auto'
end

function Bridge.GetFramework()
    local mode = selected('Framework')
    if mode == 'auto' then
        if running('qbx_core') then return 'qbox' end
        if running('qb-core') then return 'qbcore' end
        if running('es_extended') then return 'esx' end
    elseif mode == 'qbox' and running('qbx_core') then return mode
    elseif mode == 'qbcore' and running('qb-core') then return mode
    elseif mode == 'esx' and running('es_extended') then return mode end
    return 'standalone'
end

function Bridge.GetInventory()
    local mode = selected('Inventory')
    if mode == 'auto' then
        if running('ox_inventory') then return 'ox_inventory' end
        if running('qb-inventory') then return 'qb-inventory' end
        if Bridge.GetFramework() == 'esx' then return 'esx' end
    elseif mode == 'ox_inventory' and running('ox_inventory') then return mode
    elseif mode == 'qb-inventory' and running('qb-inventory') then return mode
    elseif mode == 'esx' and Bridge.GetFramework() == 'esx' then return mode end
    return 'none'
end

function Bridge.HasMoney() return Bridge.GetFramework() ~= 'standalone' end
function Bridge.HasInventory() return Bridge.GetInventory() ~= 'none' end

-- Match the existing v0.3.0 persistence keys. Do not change without migration.
function Bridge.GetPersistentId(source)
    return GetPlayerIdentifierByType(source, 'license')
end

local function validPositiveInteger(n)
    return type(n) == 'number' and n == n and n ~= math.huge and
        n > 0 and n <= 1000000000 and n % 1 == 0
end

local function safeCall(label, fn)
    local ok, result = pcall(fn)
    if not ok then
        print(('[HSC Winterfest Bridge] %s error: %s'):format(label, tostring(result)))
        return false, nil
    end
    return true, result
end

local function getQBPlayer(source)
    local core = exports['qb-core']:GetCoreObject()
    return core and core.Functions and core.Functions.GetPlayer(source)
end

local function getESXPlayer(source)
    local core = exports['es_extended']:getSharedObject()
    return core and core.GetPlayerFromId(source)
end

local function esxBalance(player, account)
    if account == 'cash' then return player.getMoney() end
    local balance = player.getAccount('bank')
    return balance and balance.money
end

function Bridge.GetMoney(source, account)
    if account ~= 'cash' and account ~= 'bank' then return nil end
    local mode = Bridge.GetFramework()
    local ok, result = safeCall('GetMoney', function()
        if mode == 'qbox' then
            return exports.qbx_core:GetMoney(source, account)
        elseif mode == 'qbcore' then
            local player = getQBPlayer(source)
            return player and player.Functions.GetMoney(account)
        elseif mode == 'esx' then
            local player = getESXPlayer(source)
            return player and esxBalance(player, account)
        end
    end)
    return ok and type(result) == 'number' and result or nil
end

local function moneyOperation(source, account, amount, reason, credit)
    if not validPositiveInteger(amount) or (account ~= 'cash' and account ~= 'bank') then return false end
    local mode = Bridge.GetFramework()
    if mode == 'standalone' then return false end
    local ok, result = safeCall(credit and 'AddMoney' or 'RemoveMoney', function()
        if mode == 'qbox' then
            if credit then return exports.qbx_core:AddMoney(source, account, amount, reason) end
            return exports.qbx_core:RemoveMoney(source, account, amount, reason)
        elseif mode == 'qbcore' then
            local player = getQBPlayer(source)
            if not player then return false end
            if credit then return player.Functions.AddMoney(account, amount, reason) end
            return player.Functions.RemoveMoney(account, amount, reason)
        elseif mode == 'esx' then
            local player = getESXPlayer(source)
            if not player then return false end
            local before = esxBalance(player, account)
            if type(before) ~= 'number' or (not credit and before < amount) then return false end
            local changed
            if account == 'cash' then
                if credit then changed = player.addMoney(amount, reason)
                else changed = player.removeMoney(amount, reason) end
            else
                if credit then changed = player.addAccountMoney('bank', amount, reason)
                else changed = player.removeAccountMoney('bank', amount, reason) end
            end
            if changed ~= nil then return changed == true end
            -- Legacy ESX versions can return nil even when successful.
            local after = esxBalance(player, account)
            if type(after) ~= 'number' then return false end
            return (credit and after >= before + amount) or (not credit and after <= before - amount)
        end
        return false
    end)
    return ok and result == true
end

function Bridge.AddMoney(source, account, amount, reason)
    return moneyOperation(source, account, amount, reason or 'HSC Winterfest reward', true)
end
function Bridge.RemoveMoney(source, account, amount, reason)
    return moneyOperation(source, account, amount, reason or 'HSC Winterfest donation', false)
end

function Bridge.GetItemCount(source, item)
    if type(item) ~= 'string' or item == '' then return nil end
    local mode = Bridge.GetInventory()
    local ok, result = safeCall('GetItemCount', function()
        if mode == 'ox_inventory' then return exports.ox_inventory:GetItemCount(source, item) end
        if mode == 'qb-inventory' then return exports['qb-inventory']:GetItemCount(source, item) end
        if mode == 'esx' then
            local player = getESXPlayer(source)
            local entry = player and player.getInventoryItem(item)
            return entry and entry.count
        end
    end)
    return ok and type(result) == 'number' and math.max(0, math.floor(result)) or nil
end

function Bridge.RemoveItem(source, item, quantity, reason)
    if type(item) ~= 'string' or item == '' or not validPositiveInteger(quantity) then return false end
    local mode = Bridge.GetInventory()
    local before = Bridge.GetItemCount(source, item)
    if not before or before < quantity then return false end
    local ok, result = safeCall('RemoveItem', function()
        if mode == 'ox_inventory' then return exports.ox_inventory:RemoveItem(source, item, quantity) end
        if mode == 'qb-inventory' then
            return exports['qb-inventory']:RemoveItem(source, item, quantity, false,
                reason or 'HSC Winterfest donation')
        end
        if mode == 'esx' then
            local player = getESXPlayer(source)
            if not player then return false end
            local changed = player.removeInventoryItem(item, quantity)
            if changed ~= nil then return changed == true end
            local after = Bridge.GetItemCount(source, item)
            return after ~= nil and after <= before - quantity
        end
        return false
    end)
    return ok and result == true
end

function Bridge.GetStatus()
    return {
        framework = Bridge.GetFramework(), inventory = Bridge.GetInventory(),
        housing = 'not-implemented' -- No current activity needs housing.
    }
end

-- Admin diagnostic; usable from server console or by ACE-authorized staff.
RegisterCommand('wfbridge', function(source)
    if source ~= 0 and not IsPlayerAceAllowed(source, 'winterfest.admin') then return end
    local status = Bridge.GetStatus()
    local output = ('HSC Winterfest bridge: framework=%s inventory=%s housing=future')
        :format(status.framework, status.inventory)
    print(output)
    if source ~= 0 then
        TriggerClientEvent('ox_lib:notify', source,
            { title = 'Winterfest Bridge', description = output, type = 'inform' })
    end
end, false)

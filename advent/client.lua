-- HSC Winterfest / Advent (client)
if not Config.Advent.Enabled then return end
local cfg = Config.Advent

local function notify(message, success)
    lib.notify({ title = cfg.Text.title, description = message, type = success and 'success' or 'error' })
end

local openAdvent

local function openShop()
    local state = lib.callback.await('hsc_winterfest:advent:server:getState', false)
    if not state or not state.ok then return notify((state and state.message) or 'Unable to load calendar.', false) end

    local options = {{ title = ('Your tickets: %s'):format(state.tickets), icon = 'ticket', disabled = true }}
    for _, prize in ipairs(cfg.Shop) do
        local id = prize.id
        options[#options + 1] = {
            title = prize.label,
            description = ('Costs %s Winterfest tickets'):format(prize.tickets),
            icon = 'gift',
            disabled = not state.canShop or state.tickets < prize.tickets,
            onSelect = function()
                local response = lib.callback.await('hsc_winterfest:advent:server:redeem', false, id)
                notify((response and response.message) or 'Redemption failed.', response and response.ok)
                if response and response.ok then openShop() end
            end
        }
    end
    if not state.canShop then
        options[#options + 1] = { title = 'A supported economy is required to redeem cash prizes.', disabled = true }
    end
    lib.registerContext({ id = 'hsc_wf_advent_shop', title = 'Advent Ticket Shop', menu = 'hsc_wf_advent_main', options = options })
    lib.showContext('hsc_wf_advent_shop')
end

openAdvent = function()
    local state = lib.callback.await('hsc_winterfest:advent:server:getState', false)
    if not state or not state.ok then return notify((state and state.message) or 'Unable to load calendar.', false) end

    local options = {
        { title = cfg.Text.intro, description = ('Season %s | Balance: %s tickets'):format(state.year, state.tickets), icon = 'snowflake', disabled = true },
        { title = 'Winterfest Ticket Shop', description = 'Redeem earned tickets for prizes', icon = 'store', onSelect = openShop }
    }
    for day = cfg.StartDay, cfg.EndDay do
        local door = day
        local claimed = state.claims[tostring(day)] == true
        local eligible = state.active and not claimed and (state.catchUp and day <= state.day or day == state.day)
        local description = claimed and 'Opened' or (eligible and 'Ready to open — surprise inside!' or 'Locked')
        options[#options + 1] = {
            title = ('December %02d'):format(day),
            description = description,
            icon = claimed and 'check-circle' or (eligible and 'gift' or 'lock'),
            disabled = not eligible,
            onSelect = function()
                local response = lib.callback.await('hsc_winterfest:advent:server:claim', false, door)
                notify((response and response.message) or 'Unable to open door.', response and response.ok)
                if response and response.ok then openAdvent() end
            end
        }
    end
    lib.registerContext({ id = 'hsc_wf_advent_main', title = cfg.Text.title, options = options })
    lib.showContext('hsc_wf_advent_main')
end

RegisterCommand(cfg.Command, function()
    if Config.UI and Config.UI.Enabled and HSCWinterfestUIOpen and HSCWinterfestUIOpen('advent') then
        return
    end
    openAdvent()
end, false)

-- Optional map interactions for the custom decorations, never required for /advent.
if not (Config.Diagnostics and Config.Diagnostics.Enabled and Config.Diagnostics.AdventKiosks == false) then
for _, kiosk in ipairs(cfg.Kiosks) do
    local point = lib.points.new({ coords = kiosk.coords, distance = cfg.KioskInteractDistance })
    function point:onEnter()
        lib.showTextUI(('[E] %s'):format(kiosk.label or cfg.Text.title))
    end
    function point:onExit()
        lib.hideTextUI()
    end
    function point:nearby()
        if IsControlJustReleased(0, 38) then
            if not (Config.UI and Config.UI.Enabled and HSCWinterfestUIOpen and HSCWinterfestUIOpen('advent')) then openAdvent() end
        end
    end
end
end

-- HSC Winterfest hub. NUI opens ONLY on command; ox_lib fallback remains available.
RegisterCommand(Config.Command, function()
    if Config.UI and Config.UI.Enabled and HSCWinterfestUIOpen and HSCWinterfestUIOpen('overview') then
        return
    end
    local options = {
        { title = 'Winterfest Passport', description = 'Your progress and the statewide Christmas Spirit goal',
            icon = 'book-open', onSelect = function() ExecuteCommand(Config.PassportCommand) end }
    }
    if Config.Advent.Enabled then
        options[#options+1] = { title = '#10 • Advent Calendar', description = 'A December surprise every day', icon = 'calendar-days',
            onSelect = function() ExecuteCommand(Config.Advent.Command) end }
    end
    if Config.Charity.Enabled then
        options[#options+1] = { title = '#9 • Christmas Charity Drive', description = 'Help the community reach its donation goal', icon = 'heart',
            onSelect = function() ExecuteCommand(Config.Charity.Command) end }
    end
    local modules = {}
    for name, cfg in pairs(Config.Activities or {}) do
        if cfg.Enabled and not cfg.Hidden then modules[#modules+1] = { name = name, cfg = cfg } end
    end
    table.sort(modules, function(a,b) return a.cfg.Number < b.cfg.Number end)
    for _, entry in ipairs(modules) do
        local command = 'wf' .. entry.name:lower()
        options[#options+1] = { title = ('#%02d • %s'):format(entry.cfg.Number, entry.cfg.Title),
            description = entry.cfg.Description, icon = 'gift',
            onSelect = function()
                if WinterfestOpenActivity then WinterfestOpenActivity(entry.name)
                else ExecuteCommand(command) end
            end }
    end
    lib.registerContext({ id = 'hsc_winterfest_main', title = 'HSC Winterfest • San Andreas Christmas', options = options })
    lib.showContext('hsc_winterfest_main')
end, false)


-- Key mapping is separate from /winterfest to preserve the existing command.
-- FiveM saves player remaps locally; updating the server default does not
-- overwrite an existing player's chosen binding.
if Config.Keybinds and Config.Keybinds.Enabled == true then
    local defaultKey = Config.Keybinds.OpenUI
    if type(defaultKey) == 'string' and defaultKey ~= '' then
        RegisterCommand('hsc_winterfest_toggle', function()
            if IsPauseMenuActive() then return end

            -- If the NUI is already opening or visible, stop/close it.
            -- When NUI owns keyboard focus, players can also close with Escape.
            if type(HSCWinterfestUIIsOpen) == 'function' and HSCWinterfestUIIsOpen() then
                if HSCWinterfestUIClose then HSCWinterfestUIClose() end
                return
            end

            -- Reuse /winterfest so NUI/fallback behavior stays identical.
            ExecuteCommand(Config.Command)
        end, false)

        RegisterKeyMapping(
            'hsc_winterfest_toggle',
            'HSC Winterfest - Open menu',
            'keyboard',
            defaultKey
        )
    end
end

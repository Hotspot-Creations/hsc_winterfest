-- #5 Winterfest Fair: on-site booth interactions.
-- Main /winterfest dashboard remains available, but is never needed to play.
-- A correct answer is verified by fair/server.lua (NOT here on the client).
if Config.Activities and Config.Activities.Fair and Config.Activities.Fair.Enabled then
    WinterfestClientPrompts.Fair = {
        trivia = 'Holiday trivia answer',
        guess = 'Guess a number from 1–5',
        wheel = 'Spin the holiday wheel?'
    }

    -- The booth question is drawn from the configured node. Options can be
    -- customized in Fair.QuickChoices without moving correct answers client-side.
    local defaults = {
        trivia = { 'November', 'December', 'January', 'February' },
        guess = { '1', '2', '3', '4', '5' },
    }

    WinterfestFairInteract = function(node, submit)
        if node.game ~= 'trivia' and node.game ~= 'guess' then return false end
        if not node.coords then return false end
        if type(submit) ~= 'function' then return false end

        local cfg = Config.Activities.Fair
        local choiceGroups = cfg.QuickChoices or {}
        local answers = choiceGroups[node.id] or defaults[node.game]
        if type(answers) ~= 'table' or #answers == 0 then return false end
        local options = {
            { title = node.detail or 'Make your choice', icon = 'circle-question', disabled = true },
        }
        for i, answer in ipairs(answers) do
            if type(answer) == 'string' or type(answer) == 'number' then
                local choice = tostring(answer)
                options[#options + 1] = {
                    title = choice,
                    icon = node.game == 'trivia' and 'snowflake' or 'gift',
                    onSelect = function()
                        -- Pass the selected answer to the existing proximity and
                        -- server-reward checks. No reward logic is client-controlled.
                        submit(choice)
                    end,
                }
            end
        end
        lib.registerContext({
            id = 'hsc_wf_fair_booth_' .. node.id,
            title = node.label,
            options = options,
        })
        lib.showContext('hsc_wf_fair_booth_' .. node.id)
        return true
    end
end

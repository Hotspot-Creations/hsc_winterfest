-- Fair gameplay, kept local to this activity.
local W = Winterfest
local U = W.Util
local fail, answerCorrect, awardResult = U.Fail, U.AnswerCorrect, U.AwardResult
local function processFair(src, name, cfg, m, state, node, idx, reply)
    -- Do not process old Snowball Toss nodes left in a server owner's config.
    if node.game == 'snowball' then return fail('Snowball Toss is not available.') end
    local day = os.date('!%Y-%m-%d')
    if m.today ~= day then m.today, m.attemptsToday, m.lastPlayed = day, 0, {} end
    m.lastPlayed = type(m.lastPlayed) == 'table' and m.lastPlayed or {}
    if (m.attemptsToday or 0) >= (cfg.MaxPlaysPerDay or 12) then return fail('Daily fair ticket limit reached. Come back tomorrow.') end
    if m.lastPlayed[node.id] and os.time() - m.lastPlayed[node.id] < (cfg.PlayCooldownSeconds or 120) then
        return fail('That booth needs time to reset. Try another game.')
    end
    if type(reply) ~= 'string' or #reply > 30 then return fail('Enter your answer or guess.') end
    local won, detail = false, ''
    if node.game == 'trivia' then
        won = answerCorrect(name, node.id, reply)
        detail = won and 'Correct answer!' or 'Not this time!'
    elseif node.game == 'guess' then
        local guess = tonumber(reply)
        if not guess or guess % 1 ~= 0 or guess < 1 or guess > 5 then return fail('Choose a number between 1 and 5.') end
        local number = math.random(1, 5)
        won, detail = guess == number, 'The gift box number was ' .. number .. '.'
    elseif node.game == 'wheel' then
        if not cfg.Wheel or cfg.Wheel.Enabled ~= false then
            return fail('Use the physical Winterfest Lucky Wheel at the fairground.')
        end
        won = math.random(1, 3) == 1
        detail = won and 'The wheel landed on the prize!' or 'The wheel landed on try again.'
    else return fail('Unknown carnival booth.') end
    m.attemptsToday = (m.attemptsToday or 0) + 1
    m.lastPlayed[node.id] = os.time()
    m.done[node.id] = true
    return awardResult(state, cfg, won and (cfg.Reward or 0) or 2,
        detail .. (won and ' Prize awarded.' or ' Consolation spirit awarded.'), 'fair')
end

W.Register('Fair', 'fair', processFair)

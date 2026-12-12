-- Shared, reusable gameplay patterns (not individual activities).
local U = Winterfest.Util
local fail, awardResult = U.Fail, U.AwardResult
local answerCorrect, completion = U.AnswerCorrect, U.Completion
local completedCount = U.CompletedCount
local function processStory(src, name, cfg, m, state, node, idx, reply, onComplete)
    if m.completed then return fail('You already completed this adventure.') end
    if idx ~= m.step then return fail('This clue is locked. Follow the previous clue first.') end
    if not answerCorrect(name, node.id, reply) then return fail('Not quite. Study the clue and try again.') end
    if m.lastAdvance and os.time() - m.lastAdvance < (cfg.MinStepSeconds or 2) then
        return fail('Take a moment to investigate the clue.')
    end
    m.step = m.step + 1
    m.lastAdvance = os.time()
    m.done[node.id] = true
    completion(m, cfg)
    local extra = m.completed and (cfg.CompletionReward or 0) or 0
    if m.completed and onComplete then
        local special = onComplete(src, name, cfg, m, state, node, idx, reply)
        if special then return special end
    end
    local result = awardResult(state, cfg, (cfg.Reward or 0) + extra,
        m.completed and ('Adventure complete: ' .. cfg.Title .. '!') or
        ('Clue %d/%d completed. Follow your next lead.'):format(idx, #cfg.Nodes),
        m.completed and 'finish' or 'clue')
    if not m.completed then result.waypoint = cfg.Nodes[m.step].coords end
    return result
end

local function processCollection(src, name, cfg, m, state, node, effect)
    if m.done[node.id] then return fail('You already found this location.') end
    m.done[node.id] = true
    local count = completedCount(m)
    if count == #cfg.Nodes then m.completed = true end
    return awardResult(state, cfg, (cfg.Reward or 0) +
        (m.completed and (cfg.CompletionReward or 0) or 0),
        m.completed and ('Collection complete: ' .. cfg.Title .. '!') or
        ('%s found! %d/%d discovered.'):format(node.label, count, #cfg.Nodes),
        effect or 'collect')
end

Winterfest.Patterns = { Story = processStory, Collection = processCollection }

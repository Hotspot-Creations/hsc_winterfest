-- Workshop gameplay, kept local to this activity.
local W = Winterfest
local U = W.Util
local fail, nodeById, awardResult = U.Fail, U.NodeById, U.AwardResult
local function processWorkshop(src, name, cfg, m, state, node)
    local day = os.date('!%Y-%m-%d')
    if m.today ~= day then m.today, m.cycles, m.step, m.lastAdvance = day, 0, 1, nil end
    if (m.cycles or 0) >= (cfg.MaxToysPerDay or 5) then return fail('Toy quota reached for today.') end
    local _, idx = nodeById(cfg, node.id)
    if idx ~= (m.step or 1) then return fail('Complete the current workshop stage first.') end
    if m.lastAdvance and os.time() - m.lastAdvance < (cfg.MinStepSeconds or 3) then return fail('Finish the current toy-making step first.') end
    m.lastAdvance = os.time()
    m.step = m.step + 1
    if m.step > #cfg.Nodes then
        m.step, m.cycles = 1, (m.cycles or 0) + 1
        m.done['toy_' .. m.cycles .. '_' .. day] = true
        return awardResult(state, cfg, (cfg.Reward or 0) + (cfg.CompletionReward or 0),
            ('Toy %d/%d shipped!'):format(m.cycles, cfg.MaxToysPerDay or 5), 'workshop')
    end
    return awardResult(state, cfg, cfg.Reward or 0,
        ('Step finished. Next: %s'):format(cfg.Nodes[m.step].label), 'workshop')
end

W.Register('Workshop', 'workshop', processWorkshop)

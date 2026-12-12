-- #6: Christmas Puzzle Trail. Uses shared saved story progression, but keeps
-- puzzle-specific answer safety here rather than in the shared core.
local W = Winterfest
W.Register('Puzzles', 'story', function(src, name, cfg, progress, state, node, index, reply)
    local answers = WinterfestAnswers and WinterfestAnswers.Puzzles
    if type(answers) ~= 'table' or type(answers[node.id]) ~= 'string' or answers[node.id] == '' then
        print(('[HSC Winterfest Puzzles] Missing server-side answer for node %s'):format(tostring(node.id)))
        return W.Util.Fail('This puzzle is unavailable. Please notify staff.')
    end
    if type(reply) ~= 'string' or #reply < 1 or #reply > 60 then
        return W.Util.Fail('Enter a short answer to the riddle.')
    end
    return W.Patterns.Story(src, name, cfg, progress, state, node, index, reply)
end)

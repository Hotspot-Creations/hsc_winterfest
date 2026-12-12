-- Reindeer activity: owns registration and any Reindeer-specific behavior.
local W = Winterfest
W.Register('Reindeer', 'collect', function(src, module, cfg, m, state, node) return W.Patterns.Collection(src, module, cfg, m, state, node, 'collect') end)

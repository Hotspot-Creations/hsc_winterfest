-- Scavenger activity: owns registration and any Scavenger-specific behavior.
local W = Winterfest
W.Register('Scavenger', 'collect', function(src, module, cfg, m, state, node) return W.Patterns.Collection(src, module, cfg, m, state, node, 'collect') end)

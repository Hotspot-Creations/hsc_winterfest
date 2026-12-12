-- Decorations activity: owns registration and any Decorations-specific behavior.
local W = Winterfest
W.Register('Decorations', 'collect', function(src, module, cfg, m, state, node) return W.Patterns.Collection(src, module, cfg, m, state, node, 'lights') end)

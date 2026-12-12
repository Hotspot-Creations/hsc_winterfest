-- Heist activity: owns registration and any Heist-specific behavior.
local W = Winterfest
W.Register('Heist', 'story', function(...) return W.Patterns.Story(...) end)

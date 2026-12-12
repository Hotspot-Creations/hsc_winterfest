-- HSC Winterfest V1.0.1 - first-visit help and optional short tour.
-- Loaded AFTER shared/config.lua. Does not change existing gameplay.
Config = Config or {}
Config.WinterfestOnboarding = {
    Enabled = true,
    ShowJoinHint = true,
    JoinDelayMs = 12000,        -- Allow Qbox multicharacter/spawn to finish.
    AutoOfferTour = true,
    Version = 1,               -- Increase to offer the tour again after a major UI redesign.

    -- Optional text overrides keyed by visible Config.UI.Tabs entries.
    Guide = {
        activities = 'Choose GPS to mark a destination. Travel there before selecting Interact.',
        santa = 'Start in the journal and follow your current clue.',
    },
}

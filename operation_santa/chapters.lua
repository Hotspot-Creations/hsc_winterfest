local C = Config.OperationSanta
if not C then error('[Operation Santa] Load operation_santa/config.lua before chapters.lua') end

C.Chapters = {
    [1] = { Title = 'Chapter 1: Santa Has Disappeared', Description = 'The Winterfest deliveries stopped without warning.' },
    [2] = { Title = 'Chapter 2: Following the Trail', Description = 'Find out who intercepted the gift route.' },
}

-- Each step runs sequentially. Progress is saved server-side per Qbox citizenid.
-- A position is read from C.NPCs[step.Npc].Position or C.Locations[step.Location].
C.Steps = {
    {
        Id = 'c1_01_report', Chapter = 1, Type = 'npc', Npc = 'elara',
        Title = 'Meet Elara at Winterfest HQ',
        Description = 'An urgent message has arrived at the festival office.',
        Dialogue = 'The sleigh came back, but Santa did not. Nobody saw him leave, and the deliveries have stopped. Please check the sleigh before the town notices.',
        Journal = 'Elara reported Santa missing. The sleigh returned empty and the deliveries stopped.',
    },
    {
        Id = 'c1_02_sleigh', Chapter = 1, Type = 'inspect', Location = 'sleigh',
        Title = 'Inspect the empty sleigh',
        Description = 'Search the harness and cargo area for signs of a struggle.',
        Dialogue = 'The harness was cut cleanly. Black wax flakes cling to the seat, and a delivery strap looks as though something heavy was dragged away.',
        Journal = 'Sleigh evidence: cut harness, black wax flakes, a dragged cargo strap.',
    },
    {
        Id = 'c1_03_ribbon', Chapter = 1, Type = 'inspect', Location = 'ribbon',
        Title = 'Recover the torn green ribbon',
        Description = 'A fragment was spotted near the festival loading area.',
        Dialogue = 'You recover a ribbon torn from a gift crate. It smells of fuel, not pine, and the stitching matches the festival delivery stock.',
        Journal = 'A delivery ribbon was found near the loading area. It smelled of fuel.',
    },
    {
        Id = 'c1_04_ledger', Chapter = 1, Type = 'inspect', Location = 'ledger',
        Title = 'Review the damaged gift ledger',
        Description = 'Check the manifest for missing deliveries and unusual counts.',
        Dialogue = 'The final entry lists SIX crates, TWO sleigh bells, and FOUR ceremonial ribbons. The last page was ripped out. A small eight-point mark was stamped in black wax.',
        Journal = 'Ledger counts: 6 crates, 2 bells, 4 ribbons. One page torn; eight-point wax seal.',
    },
    {
        Id = 'c1_05_return', Chapter = 1, Type = 'npc', Npc = 'elara',
        Title = 'Report your findings to Elara',
        Description = 'Bring the evidence back to the festival coordinator.',
        Dialogue = 'This was no accident. A witness near Sandy saw a van carrying the missing crates. Follow the route quietly. If they know we are looking, they may move Santa again.',
        Journal = 'Chapter 1 complete: the sleigh was sabotaged. Elara directed the search toward Sandy.',
    },
    {
        Id = 'c2_01_crate', Chapter = 2, Type = 'inspect', Location = 'crate',
        Title = 'Find the abandoned gift crate',
        Description = 'The old route passes a damaged stack of delivery boxes.',
        Dialogue = 'A crate is split open. A route tag is marked 24/12. Its latch carries the same black wax you found on the sleigh.',
        Journal = 'An abandoned crate matched the sleigh wax; route label 24/12.',
    },
    {
        Id = 'c2_02_witness', Chapter = 2, Type = 'npc', Npc = 'wade',
        Title = 'Question the route witness',
        Description = 'A local resident saw a suspicious van.',
        Dialogue = 'I saw a pale van heading east, loaded with SIX crates. No holiday markings. Someone inside kept ringing a broken bell. They stopped near the old radio equipment.',
        Journal = 'Wade saw a pale van with 6 crates and heard a broken bell near radio equipment.',
    },
    {
        Id = 'c2_03_radio', Chapter = 2, Type = 'inspect', Location = 'radio',
        Title = 'Inspect the damaged radio relay',
        Description = 'Find what signal the kidnappers left behind.',
        Dialogue = 'A short recording loops: "Counts first. Crates, bells, ribbons." The relay repeats a location beacon, but the keypad is locked.',
        Journal = 'Radio instruction: enter the counts in the order crates, bells, ribbons.',
    },
    {
        Id = 'c2_04_code', Chapter = 2, Type = 'puzzle', Location = 'terminal',
        Title = 'Decode the relay keypad',
        Description = 'Use the ledger counts in the order supplied by the radio.',
        Dialogue = 'The relay unlocks. A beacon points toward an abandoned holiday supply cache.',
        Journal = 'The radio relay was decoded. Its beacon revealed a supply cache.',
    },
    {
        Id = 'c2_05_cache', Chapter = 2, Type = 'inspect', Location = 'stash',
        Title = 'Examine the hidden supply cache',
        Description = 'Look for evidence connecting the crate theft to Santa.',
        Dialogue = 'You find a note from a crew calling itself the Black Bell. Its eight-point seal matches the ledger. The note mentions a prisoner and a transfer planned before dawn.',
        Journal = 'The Black Bell crew appears responsible. Their note refers to a prisoner and a transfer.',
    },
    {
        Id = 'c2_06_return', Chapter = 2, Type = 'npc', Npc = 'elara',
        Title = 'Return to Elara with the evidence',
        Description = 'Explain who intercepted the route and what you discovered.',
        Dialogue = 'The Black Bell crew. We have enough proof to plan a rescue. Keep this quiet until we have a safe route in. The next phase is to find and free Santa.',
        Journal = 'Chapter 2 complete: the Black Bell crew is implicated; Santa rescue is next.',
    },
}

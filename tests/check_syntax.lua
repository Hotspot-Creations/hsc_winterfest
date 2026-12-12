local root = arg[0]:match('^(.*)/tests/') or '.'
for _, name in ipairs({
    'fxmanifest.lua', 'shared/config.lua', 'bridge/server.lua',
    'client/main.lua', 'ui/client.lua', 'advent/client.lua', 'advent/server.lua',
    'charity/client.lua', 'charity/server.lua',
    'core/server.lua', 'utils/server.lua', 'core/client.lua', 'server/answers.lua',
    'scavenger/client.lua', 'deliveries/client.lua', 'santa/client.lua', 'rescues/client.lua',
    'heist/client.lua', 'puzzles/client.lua', 'fair/client.lua', 'fair/wheel_client.lua',
    'racing/client.lua', 'decorations/client.lua', 'celebration/client.lua',
    'santa/server.lua', 'scavenger/server.lua', 'deliveries/server.lua',
    'heist/server.lua', 'fair/server.lua', 'fair/wheel_server.lua', 'puzzles/server.lua',
    'decorations/server.lua', 'reindeer/server.lua', 'racing/server.lua',
    'workshop/server.lua', 'photos/server.lua', 'rescues/server.lua',
    'secrets/server.lua', 'celebration/server.lua',
    'tests/mock_server_tests.lua', 'tests/mock_bridge_tests.lua',
    'tests/mock_full_suite.lua', 'tests/mock_ui_bridge.lua',
    'tests/mock_santa_qa.lua', 'tests/check_scavenger_layout.lua',
    'tests/mock_wheel_server.lua'
}) do
    local chunk, err = loadfile(root .. '/' .. name)
    assert(chunk, name .. ': ' .. (err or 'unknown syntax error'))
    print('PASS syntax  ' .. name)
end

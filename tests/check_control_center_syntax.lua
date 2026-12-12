for _, file in ipairs({
    'control_center/config.lua',
    'control_center/server.lua',
    'control_center/client.lua',
    'tests/mock_control_center_server.lua',
}) do
    local chunk, err = loadfile(file)
    assert(chunk, file .. ': ' .. tostring(err))
end
print('control centre Lua syntax OK')

-- Test companion only. A map also starts if Factorio silently omits a mod.
script.on_event(defines.events.on_tick, function()
  local mode, version = script.test_arg:match('^([^:]+):(.+)$')
  assert(mode == 'base' or mode == 'space-age')
  assert(script.active_mods.overelevation == version, 'Wrong Overelevation build')
  for _, name in ipairs({'quality', 'elevated-rails', 'recycler', 'space-age'}) do
    assert((script.active_mods[name] ~= nil) == (mode == 'space-age'), name)
  end
  log('OVERELEVATION_STARTUP_OK ' .. script.test_arg)
  script.finish_test(true)
end)

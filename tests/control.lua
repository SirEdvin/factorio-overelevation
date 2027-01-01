-- Private companion: the saved tick is the last warm observation, not the
-- time at which the host notices the save file on disk.
local case = require('case')
local fixture = require('fixture')
local first = true

local function check_profile()
  assert(script.active_mods.overelevation == case.version, 'Wrong Overelevation build')
  for _, name in ipairs({'quality', 'elevated-rails', 'recycler', 'space-age'}) do
    assert((script.active_mods[name] ~= nil) == (case.mode == 'space-age'), name)
  end
end

local function mark(phase)
  log('OVERELEVATION_' .. phase .. '_OK ' .. case.id .. ' tick=' .. game.tick)
end

script.on_init(function()
  check_profile()
  storage.id = case.id
  storage.step = 0
  if case.client then
    remote.call('freeplay', 'set_disable_crashsite', true)
    remote.call('freeplay', 'set_skip_intro', true)
  end
  mark('CREATE')
end)

if case.client then
  script.on_event(defines.events.on_tick, function()
    check_profile()
    assert(storage.id == case.id)
    if fixture(game.get_player(1)) then
      mark('CLIENT')
      script.on_event(defines.events.on_tick, nil)
    end
  end)
  return
end

script.on_event(defines.events.on_tick, function()
  local warm = game.is_multiplayer()
  if first then
    first = false
    check_profile()
    assert(storage.id == case.id)
    if warm then
      assert(storage.step == 0)
    else
      assert(script.test_arg == case.id and storage.saved == game.tick - 1, 'Wrong checkpoint')
    end
  end
  if warm and storage.saved then return end
  storage.step = storage.step + 1
  if not fixture(storage.step, warm) then return end
  if warm then
    storage.saved = game.tick
    game.server_save('checkpoint')
    mark('WARM')
  else
    assert(not case.fail, 'Deliberate cold assertion')
    mark('RELOAD')
    script.finish_test(true)
  end
end)

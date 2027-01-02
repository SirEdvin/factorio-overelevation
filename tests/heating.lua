-- Can a detached native lane obey a cold world's heating requirement?
local function lane(s, y)
  local parts = {}
  for x = 1, 4 do
    parts[x] = assert(s.create_entity{name = 'transport-belt', position = {x + 0.5, y + 0.5},
      direction = defines.direction.east, force = 'player'})
  end
  return parts
end

local function lab(name)
  local s = game.create_surface(name)
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({0,0}, 1)
  s.force_generate_chunk_requests()
  return s
end

local function wire(s, belt, x)
  local sensor = assert(s.create_entity{name = 'oe-test-heat', position = {x + 0.5, 4.5}, force = 'player'})
  local ctrl = sensor.get_or_create_control_behavior()
  local signal = {type = 'virtual', name = 'signal-I', quality = 'normal'}
  ctrl.parameters = {first_constant = 1, operation = '+', second_constant = 0, output_signal = signal}
  local id = defines.wire_connector_id
  assert(sensor.get_wire_connector(id.combinator_output_red, true).connect_to(belt.get_wire_connector(id.circuit_red, true), false,
    defines.wire_origin.script))
  local gate = belt.get_or_create_control_behavior()
  gate.circuit_condition = {first_signal = signal, comparator = '>', constant = 0}
  gate.circuit_enable_disable = true
  return sensor
end

local function held(parts)
  local counts = {}
  for i, e in ipairs(parts) do counts[i] = e.get_transport_line(1).get_item_count('iron-plate') end
  assert(counts[1] + counts[2] + counts[3] + counts[4] == 1)
  return table.concat(counts)
end

return function(step, warm)
  local cold = script.active_mods['space-age'] ~= nil
  if step == 1 then
    local ground = lab('oe-heat-world')
    if cold then game.planets.aquilo.associate_surface(ground) end
    local deck = lab('oe-heat-carrier')
    storage.ground = lane(ground, 0)
    storage.isolated = lane(deck, 0)
    storage.gated = lane(deck, 4)
    assert(prototypes.entity['oe-test-heat'].heating_energy == prototypes.entity['transport-belt'].heating_energy)
    storage.sensors = {}
    for i, e in ipairs(storage.gated) do storage.sensors[i] = wire(ground, e, i) end
    game.speed = 16
  elseif step == 1200 then
    for _, row in ipairs{storage.ground, storage.isolated, storage.gated} do
      assert(row[1].get_transport_line(1).insert_at_back('iron-plate'))
    end
  elseif step == 1400 then
    game.speed = 1
  elseif step == 1500 or step == 1501 or step == 1800 then
    local reference, raw, gated = held(storage.ground), held(storage.isolated), held(storage.gated)
    log('OE_HEAT ground=' .. reference .. ' raw=' .. raw .. ' gated=' .. gated ..
      ' frozen=' .. tostring(storage.ground[1].frozen) .. ' sensor=' .. tostring(storage.sensors[1].frozen) ..
      ' disabled=' .. tostring(storage.gated[1].disabled_by_control_behavior))
    assert(storage.ground[1].frozen == cold and raw == '0001')
    assert(reference == (cold and '1000' or '0001'))
    assert(gated == reference, 'Detached lane bypasses heating')
    if step == 1800 and cold then
      for i, sensor in ipairs(storage.sensors) do
        local heater = assert(sensor.surface.create_entity{name = 'heat-pipe',
          position = {i + 0.5, 5.5}, force = 'player'})
        heater.temperature = 500
      end
    end
  elseif step == 2400 then
    assert(not storage.sensors[1].frozen)
    assert(held(storage.gated) == '0001')
  end
  return step == 1500 or step == 2400
end

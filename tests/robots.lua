local names = {'oe-test-support', 'oe-test-carrier'}
local cost = {'steel-plate', 'transport-belt'}
local east, south = defines.direction.east, defines.direction.south

local function put(s, name, x, y)
  local spec = {name = name, position = {x, y}, force = 'player', direction = east}
  assert(s.can_place_entity(spec), name)
  return (assert(s.create_entity(spec), name))
end

local function setup(first)
  local s = game.create_surface('oe-bots-' .. first)
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({0,0}, 2)
  s.force_generate_chunk_requests()
  game.forces.player.chart(s, {{-16,-16},{32,32}})
  local port = put(s, 'roboport', 0, 0)
  local chest = put(s, 'storage-chest', 3.5, 0.5)
  assert(port.get_inventory(defines.inventory.roboport_robot).insert{name = 'construction-robot', count = 4} == 4)
  local inv = game.create_inventory(1)
  local bp = inv[1]
  assert(bp.set_stack('blueprint'))
  local parts = {}
  for i, name in ipairs(names) do parts[i] = put(s, name, 12.5, 12.5) end
  bp.create_blueprint{surface = s, force = 'player', area = {{12,12},{13,13}}}
  assert(#bp.get_blueprint_entities() == 2, 'Blueprint lost a component')
  for _, e in ipairs(parts) do assert(e.destroy()) end
  return {s = s, first = first, port = port, chest = chest, inv = inv, built = {}, mined = {}}
end

local function stamp(r, y)
  local ghosts = r.inv[1].build_blueprint{surface = r.s, position = {8.5, y}, direction = east,
    force = 'player', skip_fog_of_war = false}
  assert(#ghosts == 2, 'Ghost count: ' .. #ghosts)
  local pair = {}
  for _, ghost in ipairs(ghosts) do
    assert(ghost.valid and ghost.type == 'entity-ghost' and ghost.direction == south)
    pair[ghost.ghost_name] = ghost
  end
  local a, b = pair[names[1]], pair[names[2]]
  assert(a.position.x == b.position.x and a.position.y == b.position.y)
  return {a, b}
end

local function row(e)
  for _, r in ipairs(storage.rows) do if e.surface == r.s then return r end end
  error('Unexpected surface')
end

script.on_event(defines.events.on_robot_built_entity, function(event)
  local e = event.entity
  local r = row(e)
  local i = e.name == names[1] and 1 or 2
  assert(e.name == names[i] and e.direction == south and not r.built[i])
  assert(event.robot.valid and (i == r.first or r.built[r.first]))
  r.built[i] = e
  log('OE_BUILD first=' .. r.first .. ' part=' .. e.name)
end)

script.on_event(defines.events.on_robot_mined_entity, function(event)
  local e = event.entity
  local r = row(e)
  local i = e.name == names[1] and 1 or 2
  assert(e == r.built[i] and not r.mined[i] and event.buffer.get_item_count(cost[i]) == 1)
  r.mined[i] = true
end)

local function check_partial(r)
  assert(r.built[r.first] and r.built[r.first].valid and not r.built[3-r.first])
  assert(r.ghosts[3-r.first].valid and not r.ghosts[r.first].valid)
  assert(r.chest.get_item_count() == 0)
end

local function tick(r, step)
  r.port.energy = 100000000
  if step == 120 then
    r.ghosts = stamp(r, 0.5)
    for _, g in ipairs(stamp(r, 5.5)) do assert(g.destroy()) end
    assert(r.chest.insert{name = cost[r.first], count = 1} == 1)
  elseif step == 1600 or step == 1601 then
    check_partial(r)
    if step == 1601 then assert(r.chest.insert{name = cost[3-r.first], count = 1} == 1) end
  elseif step == 3200 then
    assert(r.chest.get_item_count() == 0 and not r.ghosts[3-r.first].valid)
    assert(r.built[1].valid and r.built[2].valid)
    r.carrier = put(r.s, 'transport-belt', 20.5, 0.5)
    assert(r.carrier.get_transport_line(1).insert_at_back('iron-plate'))
    for _, e in ipairs(r.built) do
      e.minable_flag = false
      e.order_deconstruction('player')
      assert(not e.to_be_deconstructed(), 'Loaded proxy marked')
    end
  elseif step == 4000 then
    local line = r.carrier.get_transport_line(1)
    assert(line.get_item_count('iron-plate') == 1 and line.remove_item('iron-plate') == 1)
    assert(r.carrier.destroy())
    for _, e in ipairs(r.built) do
      assert(e.valid)
      e.minable_flag = true
      assert(e.order_deconstruction('player'))
    end
  elseif step == 6000 then
    assert(r.mined[1] and r.mined[2] and not r.built[1].valid and not r.built[2].valid)
    assert(r.chest.get_item_count() == 2)
    for _, item in ipairs(cost) do assert(r.chest.get_item_count(item) == 1) end
    assert(r.s.count_entities_filtered{name = {names[1], names[2], 'entity-ghost', 'item-on-ground',
      'item-request-proxy', 'transport-belt', 'construction-robot'}} == 0)
    assert(r.port.get_inventory(defines.inventory.roboport_robot).get_item_count('construction-robot') == 4)
    r.inv.destroy()
    log('OE_REFUND first=' .. r.first .. ' support=1 carrier=1')
  end
end

return function(step, warm)
  if step == 1 then storage.rows = {setup(1), setup(2)}; game.speed = 16 end
  if step == 1500 then game.speed = 1 end
  for _, r in ipairs(storage.rows) do tick(r, step) end
  return step == 1600 or step == 6000
end

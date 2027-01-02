-- Capture a complete six-payment splitter incline plus a separate supported
-- pipe and a ground belt. Force research is the only difference on repaste.
local function setup()
  local s = game.create_surface('oe-paste')
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({0,0}, 2)
  s.force_generate_chunk_requests()
  local author = game.create_force('author')
  author.technologies['oe-elevation-2'].research_recursive()
  local f = game.forces.player
  f.technologies['oe-elevation-1'].research_recursive()
  f.chart(s, {{-32,-32},{32,32}})
  local function put(name, x, y, force)
    local spec = {name = name, position = {x,y}, force = force or author, direction = defines.direction.east}
    assert(s.can_place_entity(spec), name)
    return (assert(s.create_entity(spec), name))
  end
  local port = put('roboport', 0, 0, f)
  local chest = put('storage-chest', 3.5, .5, f)
  assert(port.get_inventory(defines.inventory.roboport_robot).insert{name = 'construction-robot', count = 10} == 10)
  for item, n in pairs{['oe-support'] = 2, ['oe-ramp'] = 1, ['transport-belt'] = 4, splitter = 1, pipe = 1} do
    assert(chest.insert{name = item, count = n} == n)
  end
  put('oe-part-1-2-splitter', -14.5, 1)
  put('oe-part-1-2-oe-support', -14.5, .5)
  put('oe-branch-1-2-oe-ramp', -12.5, 1.5)
  for i = 1, 3 do put('oe-part-1-2-transport-belt', -14.5+i, 1.5) end
  put('oe-node-1-1-pipe', -14.5, 4.5)
  put('oe-part-1-1-oe-support', -14.5, 4.5)
  put('transport-belt', -12.5, 4.5)
  local inv = game.create_inventory(1)
  local bp = inv[1]
  assert(bp.set_stack('blueprint'))
  bp.create_blueprint{surface = s, area = {{-16,-1},{-10,6}}, force = author}
  local entities = bp.get_blueprint_entities()
  assert(#entities == 9, serpent.line(entities))
  for _, e in pairs(entities) do bp.set_blueprint_entity_tag(e.entity_number, 'level', 1) end
  storage.s, storage.inv, storage.chest, storage.port = s, inv, chest, port
end

local function stamp(player)
  return storage.inv[1].build_blueprint{surface = storage.s, position = {12,3},
    force = 'player', by_player = player, raise_built = true}
end

local function inspect(partial)
  local s, chest = storage.s, storage.chest
  local area = {{6,-4},{20,10}}
  assert(s.count_entities_filtered{area = area, name = {'entity-ghost','item-request-proxy','item-on-ground'}} == 0)
  local parts = s.find_entities_filtered{area = area, type = {'simple-entity-with-owner','container'}, force = 'player'}
  assert(#parts == (partial and 2 or 8), #parts)
  assert(s.count_entities_filtered{area = area, name = 'transport-belt', force = 'player'} == 1)
  if partial then
    assert(chest.get_item_count() == 6 and chest.get_item_count('splitter') == 1)
    assert(chest.get_item_count('oe-ramp') == 1 and chest.get_item_count('transport-belt') == 3)
    assert(chest.get_item_count('oe-support') == 1 and chest.get_item_count('pipe') == 0)
    for _, e in pairs(parts) do assert(e.name == 'oe-node-1-1-pipe' or e.name == 'oe-part-1-1-oe-support') end
    storage.existing = parts
  else
    assert(chest.get_item_count() == 0)
    for _, e in pairs(storage.existing) do assert(e.valid) end
  end
end

return function(step, warm)
  if step == 1 then setup(); game.speed = 16 end
  storage.port.energy = 100000000
  if step == 120 then
    local control = storage.inv[1].build_blueprint{surface = storage.s, position = {12,15},
      force = 'player', raise_built = false}
    assert(#control == 9, 'Ungated control: ' .. #control)
    for _, g in pairs(control) do assert(g.destroy()) end
    local ghosts = stamp()
    local live = 0
    for _, g in pairs(ghosts) do
      if g.valid then
        log('OE_KEPT ' .. g.ghost_name)
        live = live+1
      end
    end
    assert(live == 3, 'Retained ' .. live)
    assert(storage.s.count_entities_filtered{type = 'entity-ghost', force = 'player'} == 3)
    log('OE_PASTE rejected=6 retained=3')
  elseif step == 1900 then game.speed = 1
  elseif step == 2000 or step == 2001 then
    inspect(true)
    if not warm then
      local p = assert(game.get_player(1))
      assert(p.force == game.forces.player)
      stamp(p)
      inspect(true)
      p.force.technologies['oe-elevation-2'].research_recursive()
    end
  elseif step == 2100 then
    inspect(true)
    stamp(game.get_player(1))
    assert(storage.s.count_entities_filtered{type = 'entity-ghost', force = 'player'} == 6)
  elseif step == 4200 then
    inspect(false)
    storage.inv.destroy()
    log('OE_REPASTE deferred=0 paid=6 existing=3')
  end
  return step == 2000 or step == 4200
end

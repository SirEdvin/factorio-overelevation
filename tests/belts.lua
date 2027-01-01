-- Every row has an identical supply tile (-1), 20 travel tiles and sink (20).
local east, north, south = defines.direction.east, defines.direction.north, defines.direction.south
local tags = {'electronic-circuit', 'advanced-circuit', 'copper-plate'}

local function lab(name)
  local s = game.create_surface(name)
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({10, 0}, 3)
  s.force_generate_chunk_requests()
  return s
end

local function place(s, name, x, y, direction, role)
  local spec = {name = name, position = {x + 0.5, y + 0.5}, direction = direction, type = role, force = 'player'}
  assert(s.can_place_entity(spec), name .. ' at ' .. x .. ',' .. y)
  return (assert(s.create_entity(spec), name))
end

local function link(a, b)
  assert(not a.linked_belt_neighbour and not b.linked_belt_neighbour)
  a.connect_linked_belts(b)
  assert(a.linked_belt_neighbour == b and b.linked_belt_neighbour == a)
end

local function route(world, deck, kind, y, shape, upper)
  local r = {kind = kind, shape = shape, parts = {}, sent = {0,0,0}, received = {0,0,0}, first = {}}
  local function add(s, name, x, role)
    local dx, dy, direction = x, y, east
    if shape == 'turn' and x >= 15 then
      local offset = math.min(x - 15, 2)
      dx, dy = x - offset, y - offset
      if x < 17 then direction = north end
    end
    local e = place(s, name, dx, dy, direction, role)
    r.parts[#r.parts+1] = e
    return e
  end
  local tiles = {}
  for x = -1, 20 do
    local name, role = 'transport-belt'
    if kind == 'isolated' and x > 0 and x < 19 then
      name = nil
    elseif kind ~= 'ground' and (x == 0 or x == 18 or x == 1 or x == 19) then
      name, role = 'linked-belt', x % 2 == 0 and 'input' or 'output'
    elseif kind == 'tunnel' and x >= 5 and x <= 14 then
      name = (x == 5 or x == 14) and 'oe-test-tunnel' or nil
      role = x == 5 and 'input' or 'output'
    end
    if name then
      tiles[x] = add(world, name, x, role)
    end
  end
  if kind == 'isolated' then
    -- Four transitions. Each pair of half-mouths takes one travel tile.
    -- Put the bend or side load after the upper deck discharges at x=14.
    link(tiles[0], add(deck, 'linked-belt', 0, 'output'))
    for x = 1, 18 do
      if x == 3 then
        link(add(deck, 'linked-belt', x, 'input'), add(upper, 'linked-belt', x, 'output'))
      elseif x == 14 then
        link(add(upper, 'linked-belt', x, 'input'), add(deck, 'linked-belt', x, 'output'))
      else
        add(x > 3 and x < 14 and upper or deck, 'transport-belt', x)
      end
    end
    link(add(deck, 'linked-belt', 19, 'input'), tiles[19])
  elseif kind ~= 'ground' then
    link(tiles[0], tiles[1])
    link(tiles[18], tiles[19])
    if kind == 'tunnel' then assert(tiles[5].underground_belt_neighbour == tiles[14]) end
  end
  if shape == 'side' then
    for d = 1, 3 do
      r.branch = place(kind == 'isolated' and deck or world, 'fast-transport-belt', 16, y+d, north)
      r.parts[#r.parts+1] = r.branch
    end
  end
  if kind ~= 'ground' then
    for d = -3, 3 do
      local e = place(world, 'transport-belt', 9, y+d, north)
      if d == 3 then r.iron_in = e elseif d == -3 then r.iron_out = e end
      r.pipe = place(world, 'oe-test-water', 9, y+d, north)
    end
    assert(r.pipe.insert_fluid{name = 'water', amount = 350} == 350)
    r.iron = 0
  end
  r.source, r.sink = tiles[-1], tiles[20]
  return r
end

-- Identical extraction and side-feed attempts from either neighbouring
-- height. On the tunnel candidate both reach an exposed ramp belt at x=3/4.
local function contacts(s, y, sign)
  local direction = sign == 1 and north or south
  local arm = place(s, 'fast-inserter', 3, y+sign, direction)
  local chest = place(s, 'steel-chest', 3, y+2*sign, north)
  local feeder = place(s, 'transport-belt', 4, y+sign, direction)
  assert(feeder.get_transport_line(1).insert_at_back('coal'))
  return {arm = arm, chest = chest, feeder = feeder}
end

local function inventory(r)
  local counts = {0,0,0}
  for _, e in ipairs(r.parts) do
    for i = 1, e.get_max_transport_line_index() do
      local line = e.get_transport_line(i)
      for lane, tag in ipairs(tags) do counts[lane] = counts[lane] + line.get_item_count(tag) end
    end
  end
  return counts
end

local function audit(r, step)
  local held = inventory(r)
  log('OE_BELT ' .. r.kind .. ' ' .. r.shape .. ' step=' .. step .. ' first=' .. serpent.line(r.first) ..
    ' sent=' .. serpent.line(r.sent) .. ' received=' .. serpent.line(r.received) .. ' held=' .. serpent.line(held))
  for i = 1, #tags do
    assert(r.sent[i] == r.received[i] + held[i], r.kind)
    if step == 4400 then assert(held[i] == 0) end
  end
  if r.pipe then
    local fluid = r.pipe.get_fluid_segment_fluid(1)
    assert(fluid.name == 'water' and fluid.amount == 350)
    assert(r.iron > (r.previous or 0) or step == 2501)
    r.previous = r.iron
  end
  if step == 1000 then r.before = r.received[1] end
  if step == 1800 then assert(r.received[1] - r.before == 100) end
  if step == 2500 then r.full = {r.sent[1], r.sent[2], r.sent[3]} end
  if step == 2501 then
    for i = 1, #tags do assert(r.full[i] == r.sent[i]) end
  end
  if step == 3400 then assert(r.sent[1] > r.full[1]) end
  if step == 4400 and r.branch then assert(r.received[3] > 0) end
end

return function(step, warm)
  if step == 1 then
    game.speed = 16
    local world, deck, upper = lab('oe-world'), lab('oe-carrier'), lab('oe-upper')
    storage.rows = {}
    for _, shape in ipairs{'straight', 'turn', 'side'} do
      for _, kind in ipairs{'ground', 'tunnel', 'isolated'} do
        local y = (#storage.rows - 4) * 10
        storage.rows[#storage.rows+1] = route(world, deck, kind, y, shape, upper)
      end
    end
    local above = lab('oe-above')
    storage.probes = {contacts(world, -20, 1), contacts(above, -20, -1)}
    storage.exposed = route(world, deck, 'tunnel', 60, 'straight')
    storage.control = contacts(world, 60, 1)
  end
  for _, p in ipairs(storage.probes) do
    p.arm.energy = 100000
    assert(not p.arm.pickup_target and not p.arm.held_stack.valid_for_read)
    assert(p.chest.get_item_count() == 0 and p.feeder.get_transport_line(1).get_item_count('coal') == 1)
    assert(#p.feeder.belt_neighbours.outputs == 0)
  end
  storage.control.arm.energy = 100000
  storage.exposed.source.get_transport_line(1).insert_at_back(tags[1])
  if step == 2501 then
    assert(storage.control.chest.get_item_count(tags[1]) > 0)
    assert(storage.control.feeder.get_transport_line(1).get_item_count('coal') == 0)
    log('OE_CONTACT exposed=' .. storage.control.chest.get_item_count(tags[1]) .. ' isolated=0')
  end
  if step == 2400 then game.speed = 1 end
  for index, r in ipairs(storage.rows) do
    if r.iron_in then
      r.iron_in.get_transport_line(1).insert_at_back('iron-plate')
      local line = r.iron_out.get_transport_line(1)
      assert(line.get_item_count() == line.get_item_count('iron-plate'))
      r.iron = r.iron + line.remove_item('iron-plate')
    end
    if r.branch and step <= 3400 and r.branch.get_transport_line(1).insert_at_back(tags[3]) then
      r.sent[3] = r.sent[3] + 1
    end
    for lane = 1, 2 do
      local tag = tags[lane]
      local out = r.sink.get_transport_line(lane)
      if step <= 1800 or step > 2600 then
        local side = r.branch and lane == 2 and out.get_item_count(tags[3]) or 0
        assert(out.get_item_count() == out.get_item_count(tag) + side, 'Lane changed')
        if side > 0 then r.received[3] = r.received[3] + out.remove_item(tags[3]) end
        local n = out.remove_item{name = tag, count = 1}
        if n > 0 and not r.first[lane] then r.first[lane] = step - 1 end
        r.received[lane] = r.received[lane] + n
      end
      local feed = not r.branch or lane == 1 or step % 16 == 1
      if feed and step <= 3400 and r.source.get_transport_line(lane).insert_at_back(tag) then
        r.sent[lane] = r.sent[lane] + 1
      end
    end
    if step == 1000 or step == 1800 or step == 2500 or step == 2501 or step == 3400 or step == 4400 then
      audit(r, step)
      if r.kind == 'isolated' then
        local ground = storage.rows[index-2]
        for i = 1, #tags do
          assert(ground.first[i] == r.first[i] and ground.received[i] == r.received[i]
            and ground.sent[i] == r.sent[i], r.shape .. ' differs from control at ' .. step)
        end
      end
    end
  end
  return step == 2500 or step == 4400
end

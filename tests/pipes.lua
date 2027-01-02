local function put(name, x, y)
  local spec = {name = name, position = {x + (name == 'pump' and 1 or 0.5), y + 0.5},
    direction = name == 'pump' and defines.direction.east or defines.direction.north, force = 'player'}
  local s = storage.surface
  assert(s.can_place_entity(spec), name .. ' at ' .. x .. ',' .. y)
  return (assert(s.create_entity(spec), name))
end

local function segment(e) return e.get_fluid_segment_id(1) end
local function volume(e, name)
  local f = e.get_fluid_segment_fluid(1)
  if not f then return 0 end
  assert(f.name == name and f.temperature == 25, serpent.line(f))
  return f.amount
end

local function join(a, b)
  assert(not a.get_fluid_box_linked_connection(1) and not b.get_fluid_box_linked_connection(1))
  local l, r = a.get_fluid_segment_fluid(1), b.get_fluid_segment_fluid(1)
  if l and r and l.name ~= r.name then return false end
  a.add_fluid_box_linked_connection(1, b, 1)
  assert(a.get_fluid_box_linked_connection(1) == b and segment(a) == segment(b))
  return true
end

local function supply(e, name, amount)
  assert(e.insert_fluid{name = name, amount = amount, temperature = 25} == amount)
end

local function pipeline(y, length)
  local t = {length = length}
  for x = 1, length do
    local role = x == 5 and 'west' or x == 6 and 'east' or x == length and 'outlet' or 'plain'
    local e = put('oe-test-pipe-2-' .. role, x, y)
    assert(e.get_fluid_capacity(1) == 200)
    if x == 5 then t.west = e elseif x == 6 then t.east = e end
  end
  t.pump = put('pump', length+1, y)
  t.sink = put('pipe', length+3, y)
  assert(segment(t.west) ~= segment(t.east))
  supply(t.west, 'water', 1000)
  return t
end

local function setup()
  local s = game.create_surface('oe-fluid')
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({0,0}, 2)
  s.force_generate_chunk_requests()
  storage.surface = s
  storage.rows = {pipeline(0, 10), pipeline(10, 16)}
  for y = -3, 3 do
    storage.ground = put('pipe', 4, y)
    storage.gas = put('oe-test-pipe-1-plain', 4, y)
  end
  supply(storage.ground, 'crude-oil', 350)
  supply(storage.gas, 'petroleum-gas', 350)
  local other = put('oe-test-pipe-1-restricted', 4, 4)
  assert(segment(other) ~= segment(storage.gas))
  local a, b = put('oe-test-pipe-1-west', 1, 20), put('oe-test-pipe-1-east', 2, 20)
  supply(a, 'water', 50)
  supply(b, 'petroleum-gas', 50)
  assert(not join(a, b) and segment(a) ~= segment(b))
  assert(volume(a, 'water') == 50 and volume(b, 'petroleum-gas') == 50)
end

local function audit(t, step)
  local held = volume(t.west, 'water')
  if segment(t.west) ~= segment(t.east) then held = held + volume(t.east, 'water') end
  local pump, sink = t.pump.get_fluid_count('water'), volume(t.sink, 'water')
  log('OE_FLUID step=' .. step .. ' length=' .. t.length .. ' held=' .. held .. ' pump=' .. pump .. ' sink=' .. sink)
  assert(math.abs(held + pump + sink + (t.removed or 0) - 1000) < 0.001)
  return sink
end

return function(step, warm)
  if step == 1 then setup() end
  assert(volume(storage.ground, 'crude-oil') == 350 and volume(storage.gas, 'petroleum-gas') == 350)
  for _, t in ipairs(storage.rows) do
    t.pump.energy = 100000
    if step == 30 then
      assert(audit(t, step) == 0 and volume(t.west, 'water') == 1000 and volume(t.east, 'water') == 0)
      assert(join(t.west, t.east))
      assert(t.west.get_fluid_segment_capacity(1) == t.length * 200)
    elseif step == 120 or step == 121 then
      local sink = audit(t, step)
      if t.length > 12 then
        assert(sink == 0 and t.west.status == defines.entity_status.pipeline_overextended)
      else
        assert(sink == 100)
        if not warm then t.removed = t.sink.extract_fluid{name = 'water', amount = 100} end
      end
    elseif step == 180 then
      local sink = audit(t, step)
      if t.length <= 12 then assert(t.removed == 100 and sink == 100) end
      t.west.remove_fluid_box_linked_connection(1)
      assert(segment(t.west) ~= segment(t.east))
      audit(t, step)
    elseif step == 240 then
      audit(t, step)
      assert(join(t.west, t.east))
      audit(t, step)
    end
  end
  return step == 120 or step == 240
end

-- Each pair occupies the same coordinates on two isolated native decks.
-- Offset the remote mouths so they cannot touch another row's ports.
local east = defines.direction.east
local red = defines.wire_connector_id.circuit_red
local signal = {type = 'virtual', name = 'signal-I', quality = 'normal'}
local sides = {'left', 'right'}
local cargo = {{'iron-plate', 'copper-plate'}, {'coal', 'stone'}}

local function entity(s, name, x, y, role)
  local spec = {name = name, position = {x + 0.5, y}, direction = east, type = role, force = 'player'}
  assert(s.can_place_entity(spec), name)
  return (assert(s.create_entity(spec), name))
end

local function incline(a, b, x, y)
  local input = entity(a, 'linked-belt', x, y, 'input')
  local output = entity(b, 'linked-belt', x + 10, y, 'output')
  assert(not input.linked_belt_neighbour and not output.linked_belt_neighbour)
  input.connect_linked_belts(output)
  return {input, output}
end

local function build(decks, level, y, side, merge)
  local s, other = decks[level], decks[3-level]
  local splitter = entity(s, 'splitter', 0, y)
  local r = {body = splitter, level = level, side = side, merge = merge, sources = {}, sinks = {},
             sent = {0,0}, got = {0,0}, outputs = {0,0}, priority = side == 1 and -level or level}
  for port = 1, 2 do
    local line = y + port - 1.5
    if port == side and merge then
      r.link = incline(other, s, -11, line)
      r.sources[port] = entity(other, 'transport-belt', -12, line)
    else
      r.sources[port] = entity(s, 'transport-belt', -1, line)
    end
    if port == side and not merge then
      r.link = incline(s, other, 1, line)
      r.sinks[port] = entity(other, 'transport-belt', 12, line)
    else
      r.sinks[port] = entity(s, 'transport-belt', 1, line)
    end
  end
  splitter.splitter_output_priority = sides[side]
  if not merge then splitter.splitter_filter = cargo[level][1] end
  local source = entity(decks[3], 'constant-combinator', level * 2, y + 0.5)
  local control = source.get_or_create_control_behavior()
  local section = control.get_section(1) or control.add_section()
  section.set_slot(1, {value = signal, min = r.priority})
  local wire = source.get_wire_connector(red, true)
  assert(wire.connect_to(splitter.get_wire_connector(red, true), false, defines.wire_origin.script))
  splitter.get_or_create_control_behavior().set_input_side = true
  return r
end

local function setup()
  local decks = {}
  for i = 1, 3 do
    local s = game.create_surface('oe-split-' .. i)
    s.generate_with_lab_tiles = true
    s.request_to_generate_chunks({0,0}, 2)
    s.force_generate_chunk_requests()
    decks[i] = s
  end
  storage.rows = {}
  for _, merge in ipairs{false, true} do
    for side = 1, 2 do
      for level = 1, 2 do
        local y = (merge and 16 or 0) + side * 5
        storage.rows[#storage.rows+1] = build(decks, level, y, side, merge)
      end
    end
  end
end

local function check(r, step)
  local s = r.body
  assert(r.link[1].linked_belt_neighbour == r.link[2] and r.link[2].linked_belt_neighbour == r.link[1])
  assert(s.get_signal(signal, red) == r.priority, 'Signal changed')
  assert(s.splitter_input_priority == sides[r.side], 'Wrong circuit priority: ' .. s.splitter_input_priority)
  assert(s.splitter_output_priority == sides[r.side])
  if not r.merge then assert(s.splitter_filter.name == cargo[r.level][1]) end
  log('OE_SPLITTER ' .. step .. ' deck=' .. r.level .. ' side=' .. sides[r.side] .. ' merge=' .. tostring(r.merge)
    .. ' sent=' .. serpent.line(r.sent) .. ' received=' .. serpent.line(r.got) .. ' outputs=' .. serpent.line(r.outputs))
  if step == 400 then
    assert(r.outputs[1] > 0 and r.outputs[2] > 0)
    r.blocked = r.outputs[r.side]
    r.other = r.outputs[3-r.side]
  elseif step == 800 or step == 801 then
    assert(r.outputs[r.side] == r.blocked and r.outputs[3-r.side] > r.other)
    if r.merge then assert(r.sent[r.side] > r.sent[3-r.side], 'Priority ineffective') end
  elseif step == 1600 then
    assert(r.outputs[r.side] > r.blocked)
    for i = 1, 2 do assert(r.sent[i] > 0 and r.sent[i] == r.got[i]) end
  end
end

return function(step, warm)
  if step == 1 then setup(); game.speed = 8 end
  if step == 700 then game.speed = 1 end
  for _, r in ipairs(storage.rows) do
    for port = 1, 2 do
      for lane = 1, 2 do
        -- Split one belt's two lanes to opposite outputs. For the merge,
        -- identify inputs by material and force contention on both lanes.
        local id = r.merge and port or lane
        local tag = cargo[r.level][id]
        if step <= 1200 and (r.merge or port == 1) and r.sources[port].get_transport_line(lane).insert_at_back(tag) then
          r.sent[id] = r.sent[id] + 1
        end
        if port ~= r.side or step <= 400 or step > 850 then
          local out = r.sinks[port].get_transport_line(lane)
          for _, item in ipairs(out.get_contents()) do
            local index = item.name == cargo[r.level][1] and 1 or 2
            assert(item.name == cargo[r.level][index], 'Foreign cargo')
            assert(r.merge or (lane == index and (port == r.side) == (index == 1)), 'Filter bypass')
            local n = out.remove_item{name = item.name, count = item.count}
            r.got[index] = r.got[index] + n
            r.outputs[port] = r.outputs[port] + n
          end
        end
      end
    end
    if step == 400 or step == 800 or step == 801 or step == 1600 then check(r, step) end
  end
  return step == 800 or step == 1600
end

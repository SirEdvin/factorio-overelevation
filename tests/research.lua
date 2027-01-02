local case = require('case')
local count = ({one = 1, two = 2, default = 3})[case.preset]
local expansion = case.mode == 'space-age'
local packs = {'automation', 'logistic', 'chemical', expansion and 'space' or 'production',
  expansion and 'electromagnetic' or 'utility'}
for i, name in ipairs(packs) do packs[i] = name .. '-science-pack' end
local function technology(i) return 'oe-elevation-' .. i end

local function check(f, level)
  for i = 1, 4 do
    local t = f.technologies[technology(i)]
    if i > count then assert(not t)
    else
      assert(t and t.enabled and t.researched == (i <= level), technology(i))
      assert(t.prerequisites[packs[i+2]] and (i == 1 or t.prerequisites[technology(i-1)]))
      local wanted = {}
      for j = 1, i+2 do wanted[packs[j]] = true end
      for _, ing in ipairs(t.research_unit_ingredients) do
        assert(wanted[ing.name] and ing.amount == 1, ing.name)
        wanted[ing.name] = nil
      end
      assert(not next(wanted))
    end
  end
  for _, name in ipairs{'oe-support','oe-ramp'} do assert(f.recipes[name].enabled == (level > 0), name) end
  if not expansion then
    assert(not f.technologies['military-science-pack'].researched)
    assert(not f.technologies['rocket-silo'].researched)
  end
end

local function supply(lab, first, last)
  local input = lab.get_inventory(defines.inventory.lab_input)
  for j = first, last do
    local n = 50 - input.get_item_count(packs[j])
    if n > 0 then assert(input.insert{name = packs[j], count = n} == n, packs[j]) end
  end
end

local function begin(f, i, step)
  -- Grant vanilla prerequisites only. The new research must finish in real labs.
  f.technologies[packs[i+2]].research_recursive()
  check(f, i-1)
  storage.locked = {}
  for _, name in ipairs{'fast-transport-belt','express-transport-belt','express-splitter','turbo-transport-belt'} do
    if f.recipes[name] then storage.locked[name] = f.recipes[name].enabled end
  end
  for _, lab in ipairs(storage.labs) do supply(lab, 1, i+1) end
  assert(f.add_research(technology(i)))
  storage.level, storage.start = i, step
end

return function(step, warm)
  local f = game.forces.player
  if step == 1 then
    local c = prototypes.mod_data['oe-catalogue'].data
    assert(c.levels == count)
    for _, part in pairs(c.parts) do assert(math.max(part.a, part.b) <= count) end
    for i = 1, 3 do
      assert((prototypes.entity['oe-part-' .. i .. '-' .. i .. '-pipe'] ~= nil) == (i <= count))
    end
    check(f, 0)
    local s = game.create_surface('oe-research')
    s.generate_with_lab_tiles = true
    s.request_to_generate_chunks({0,0}, 2)
    s.force_generate_chunk_requests()
    storage.labs = {}
    for i = 1, 10 do
      storage.labs[i] = assert(s.create_entity{name = 'lab', force = f, position = {i*4+.5, .5}})
    end
    game.speed = 16
    begin(f, 1, step)
    f.laboratory_speed_modifier = 179
  elseif not warm then
    check(f, count)
    check(game.forces['oe-other'], 0)
    check(game.create_force('oe-new'), 0)
    return true
  elseif storage.done then
    return step >= storage.done + 60
  end
  for _, lab in ipairs(storage.labs) do lab.energy = 1000000 end
  local i = storage.level
  assert(step - storage.start < 3000, 'Lab stalled at ' .. i .. ': ' .. f.research_progress)
  if step == storage.start + 60 then
    assert(f.current_research.name == technology(i) and f.research_progress == 0)
    for _, lab in ipairs(storage.labs) do supply(lab, i+2, i+2) end
  elseif f.technologies[technology(i)].researched then
    assert(step > storage.start + 60)
    check(f, i)
    for name, enabled in pairs(storage.locked) do assert(f.recipes[name].enabled == enabled, name) end
    if i == 1 then
      assert(not storage.locked['express-transport-belt'])
      check(game.create_force('oe-other'), 0)
    end
    log('OE_RESEARCH level=' .. i .. ' gate=' .. packs[i+2] .. ' units=' .. f.technologies[technology(i)].research_unit_count)
    if i == count then
      game.speed = 1
      storage.done = step
    else
      begin(f, i+1, step)
      f.laboratory_speed_modifier = 179
    end
  end
end

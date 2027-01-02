local function equal(a, b)
  if a == b then return true end
  if type(a) ~= 'table' or type(b) ~= 'table' then return false end
  for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

local function inspect(c, source, item)
  local entry = assert(c.sources[source], 'Missing ' .. source)
  assert(entry.item == item and c.items[item] == source and prototypes.item[item].place_result.name == source,
    source .. ': expected ' .. item .. ', got ' .. entry.item)
  local ground = prototypes.entity[source]
  local function compare(name)
    local p = assert(prototypes.entity[name], name)
    assert(c.entities[name] == source and name:sub(1,3) == 'oe-')
    assert(p.get_max_health() == ground.get_max_health() and not p.next_upgrade)
    assert(p.heating_energy * (name == entry.mouth and 2 or 1) == ground.heating_energy, name)
    for _, key in ipairs{'resistances', 'surface_conditions'} do
      assert(equal(p[key], ground[key]), name .. ' ' .. key)
    end
    if entry.kind == 'pipe' then
      assert(p.fluid_capacity == ground.fluid_capacity)
      assert(p.fluidbox_prototypes[1].filter == ground.fluidbox_prototypes[1].filter)
    else
      assert(p.belt_speed == ground.belt_speed and p.animation_speed_coefficient == ground.animation_speed_coefficient)
    end
  end
  if entry.kind == 'pipe' then
    for level = 1, c.levels do compare(entry.carriers[level]) end
    if source == 'fixture-pipe' then
      assert(ground.fluid_capacity == 375 and ground.fluidbox_prototypes[1].filter.name == 'water')
      for i = 1, 4 do assert(equal(entry.ports[i], {'fixture','water'})) end
    end
  else
    compare(entry.carrier)
    if entry.kind == 'transport-belt' then compare(entry.mouth); compare(entry.stop) end
  end
end

local preset = require('case').preset
return function(step, warm)
  local c = prototypes.mod_data['oe-catalogue'].data
  assert(c.levels == 3 and c.span == 10)
  local enabled = preset ~= 'off' and preset ~= 'combined'
  local excluded = preset == 'excluded' or preset == 'combined'
  assert(settings.startup['oe-auto-integrate-mods'].value == enabled)
  assert((settings.startup['oe-excluded-prototypes'].value ~= '') == excluded)
  for _, prefix in ipairs{'', 'fast-', 'express-', 'turbo-'} do
    for _, name in ipairs{'transport-belt','splitter'} do
      local source = prefix .. name
      if excluded and source == 'fast-splitter' then assert(not c.sources[source])
      elseif prefix ~= 'turbo-' or script.active_mods['space-age'] then inspect(c, source, source)
      else assert(not c.sources[source]) end
    end
  end
  inspect(c, 'pipe', 'pipe')
  for _, name in ipairs{'transport-belt','splitter','pipe'} do
    if enabled and not (excluded and name == 'pipe') then inspect(c, 'fixture-' .. name, 'bundle-' .. name)
    else assert(not c.sources['fixture-' .. name] and not c.items['bundle-' .. name]) end
  end
  if enabled then inspect(c, 'fixture-pipe-plus', 'bundle-fixture-pipe-plus')
  else assert(not c.sources['fixture-pipe-plus']) end
  for _, name in ipairs{'private-pipe','invisible-pipe','ambiguous','no-payment','oversized','conflicting',
    'oe-recursive','oe-fluid-1-conflicting','underground-belt','pipe-to-ground','linked-belt','lane-splitter'} do
    assert(not c.sources[name] and not c.items['bundle-' .. name], name)
  end
  assert(not prototypes.entity['oe-fluid-2-conflicting'])
  for name in pairs(c.entities) do assert(not c.sources[name]) end
  log('OE_CATALOGUE sources=' .. table_size(c.sources) .. ' variants=' .. table_size(c.entities))
  return true
end

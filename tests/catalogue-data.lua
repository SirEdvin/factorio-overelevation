-- The companion is a third-party provider. Neither item nor recipe names
-- identify the entity, and the splitter's sound reference is deliberately basic.
for _, kind in ipairs{'transport-belt', 'splitter', 'pipe'} do
  local p = table.deepcopy(data.raw[kind][kind])
  local item = table.deepcopy(data.raw.item[kind])
  p.name = 'fixture-' .. kind
  item.name, item.place_result = 'bundle-' .. kind, p.name
  p.next_upgrade, p.fast_replaceable_group, p.related_underground_belt = nil, nil, nil
  p.minable.result = item.name
  p.max_health = 347
  p.resistances = {{type = 'fire', percent = 41}, {type = 'impact', decrease = 8}}
  if mods['space-age'] then
    p.heating_energy = '23kW'
    p.surface_conditions = {{property = 'pressure', min = 900, max = 1100}}
  end
  if kind == 'pipe' then
    p.fluid_box.volume = 375
    p.fluid_box.filter = 'water'
    for _, port in ipairs(p.fluid_box.pipe_connections) do port.connection_category = {'fixture', 'water'} end
  else
    p.speed, p.animation_speed_coefficient = 0.0625, 24
  end
  data:extend{p, item}
end

local function extra(name, options)
  local p = table.deepcopy(data.raw.pipe.pipe)
  p.name = name
  p.next_upgrade, p.fast_replaceable_group = nil, nil
  for k, v in pairs(options or {}) do p[k] = v end
  data:extend{p}
  if name == 'no-payment' then return end
  local item = table.deepcopy(data.raw.item.pipe)
  item.name, item.place_result = 'bundle-' .. name, name
  data:extend{item}
  if name == 'ambiguous' then
    local other = table.deepcopy(item)
    other.name = 'second-payment'
    data:extend{other}
  end
end

extra('fixture-pipe-plus')
extra('private-pipe', {oe_ignore = true})
extra('invisible-pipe', {hidden = true})
extra('ambiguous')
extra('no-payment')
extra('oversized', {collision_box = {{-0.8,-0.8},{0.8,0.8}}})
extra('conflicting')
extra('oe-fluid-1-conflicting')
extra('oe-recursive')

-- Inert components: pay with existing items, not the probe entities themselves.
for name, item in pairs{['oe-test-support'] = 'steel-plate', ['oe-test-carrier'] = 'transport-belt'} do
  local p = table.deepcopy(data.raw['constant-combinator']['constant-combinator'])
  p.name = name
  p.fast_replaceable_group = nil
  p.placeable_by = {item = item, count = 1}
  p.minable = {mining_time = 0.1, result = item}
  p.collision_mask = {layers = {[name] = true}}
  data:extend{{type = 'collision-layer', name = name}, p}
end

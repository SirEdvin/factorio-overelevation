local before = assert(oe_test_recipes)
assert(data.raw['mod-data']['oe-catalogue'])
for name, recipe in pairs(before) do
  assert(table.compare(recipe, data.raw.recipe[name]), 'Changed recipe ' .. name)
end
for name in pairs(data.raw.recipe) do assert(before[name], 'Unexpected recipe ' .. name) end
for name, entry in pairs(data.raw['mod-data']['oe-catalogue'].data.sources) do
  local p = data.raw[entry.kind][name]
  if entry.kind ~= 'pipe' then
    local copy = data.raw[entry.kind][entry.carrier]
    assert(table.compare(p.belt_animation_set, copy.belt_animation_set), name)
    if entry.mouth then assert(table.compare(p.belt_animation_set, data.raw['linked-belt'][entry.mouth].belt_animation_set)) end
  end
end

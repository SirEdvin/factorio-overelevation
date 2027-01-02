local before = assert(oe_test_recipes)
assert(data.raw['mod-data']['oe-catalogue'])
for name, recipe in pairs(before) do
  assert(table.compare(recipe, data.raw.recipe[name]), 'Changed recipe ' .. name)
end
for name in pairs(data.raw.recipe) do assert(before[name], 'Unexpected recipe ' .. name) end
for name, entry in pairs(data.raw['mod-data']['oe-catalogue'].data.sources) do
  local p = data.raw[entry.kind][name]
  if entry.kind == 'pipe' then
    assert(#entry.pictures==16)
    local cross=data.raw.sprite[entry.pictures[16]]
    if name=='fixture-pipe' then
      assert(table.compare(cross.layers,p.pictures.cross[1].layers))
    else assert(cross.filename==p.pictures.cross.filename) end
  else
    local copy = data.raw[entry.kind][entry.carrier]
    assert(table.compare(p.belt_animation_set, copy.belt_animation_set), name)
    local face = assert(entry.face, name)
    assert(face.speed == p.speed*p.animation_speed_coefficient)
    local source = p.belt_animation_set.animation_set
    local atlas = source.layers and source.layers[1] or source
    if p.belt_animation_set.alternate then assert(face.half_cycle==atlas.frame_count/2)
    else assert(not face.half_cycle) end
    local east = assert(data.raw.animation[face.run4])
    local layer = east.layers and east.layers[1] or east
    assert(layer.filename == atlas.filename and layer.frame_count == atlas.frame_count)
    assert(layer.y == ((p.belt_animation_set.east_index or 1)-1)*atlas.size)
    assert(table.compare(layer.tint or {},atlas.tint or {}))
    if entry.kind=='transport-belt' then
      local function bend(key,index)
        local a = data.raw.animation[face[key]]
        assert((a.layers and a.layers[1] or a).y==(index-1)*atlas.size,key)
      end
      bend('4:0',p.belt_animation_set.west_to_north_index or 7)
      bend('0:4',p.belt_animation_set.south_to_east_index or 9)
    end
    for d=0,12,4 do
      assert(data.raw.animation[face['run'..d]])
      if entry.kind=='splitter' then
        local dir=({'north','east','south','west'})[1+d/4]
        assert(data.raw.animation[face['body'..d]].filename==p.structure[dir].filename)
      else
        for _,delta in ipairs{4,12} do assert(data.raw.animation[face[(d+delta)%16 .. ':' .. d]]) end
      end
    end
    if entry.mouth then assert(table.compare(p.belt_animation_set, data.raw['linked-belt'][entry.mouth].belt_animation_set)) end
  end
end

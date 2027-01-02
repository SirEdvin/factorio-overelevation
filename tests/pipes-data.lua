-- Each pipe keeps local volume and world coordinates. Only the two sides
-- facing the unpaid joint are linked ports; no underground shortcut.
for level = 1, 2 do
  local layer = 'oe-test-pipe-' .. level
  data:extend{{type = 'collision-layer', name = layer}}
  for _, role in ipairs{'plain', 'west', 'east', 'outlet', 'restricted'} do
    local p = table.deepcopy(data.raw.pipe.pipe)
    p.name = layer .. '-' .. role
    p.fast_replaceable_group = nil
    p.collision_mask = {layers = {[layer] = true}}
    local box = p.fluid_box
    box.volume = 100 * level
    box.max_pipeline_extent = 12
    local category = role == 'restricted' and layer .. '-other' or layer
    for i, port in ipairs(box.pipe_connections) do
      port.connection_category = category
      if role == 'outlet' and port.direction == defines.direction.east then
        port.connection_category = 'default'
      elseif (role == 'west' and port.direction == defines.direction.east)
          or (role == 'east' and port.direction == defines.direction.west) then
        box.pipe_connections[i] = {connection_type = 'linked', linked_connection_id = 1}
      end
    end
    data:extend{p}
  end
end

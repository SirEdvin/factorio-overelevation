for _,id in ipairs{'wide','sealed','water-only'} do
  local p = table.deepcopy(data.raw.pipe.pipe)
  local item = table.deepcopy(data.raw.item.pipe)
  p.name,item.name = id..'-pipe','bundle-'..id
  item.place_result,p.minable.result = p.name,item.name
  p.next_upgrade,p.fast_replaceable_group = nil,nil
  p.fluid_box.volume = 375
  if id=='water-only' then p.fluid_box.filter='water' end
  for _,port in ipairs(p.fluid_box.pipe_connections) do
    port.connection_category = id=='sealed' and 'closed' or {'default','wide'}
  end
  data:extend{p,item}
end

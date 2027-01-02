-- The same provider as the discovery tests. Both the modded and the vanilla
-- fast belt run at the splitter's speed; its sound reference is a yellow belt.
for _,kind in ipairs{'transport-belt','splitter'} do
  local entity = table.deepcopy(data.raw[kind][kind])
  local item = table.deepcopy(data.raw.item[kind])
  entity.name,item.name = 'fixture-' .. kind,'bundle-' .. kind
  item.place_result,entity.minable.result = entity.name,item.name
  item.localised_name = kind == 'splitter' and 'Test splitter' or 'Test belt'
  entity.localised_name = item.localised_name
  entity.next_upgrade,entity.fast_replaceable_group,entity.related_underground_belt = nil,nil,nil
  entity.speed,entity.animation_speed_coefficient = .0625,24
  -- Distinct from the equally fast red tier and the source of the clone.
  entity.belt_animation_set.animation_set.tint={.35,.95,.8,1}
  data:extend{entity,item}
end

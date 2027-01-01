local tool = table.deepcopy(data.raw['selection-tool']['selection-tool'])
tool.name = 'oe-test-planner'
tool.flags = {'only-in-cursor', 'not-stackable', 'spawnable'}
tool.localised_name = {'item-name.blueprint'}
data:extend{tool}
for level = 1, 3 do
  local part = table.deepcopy(data.raw['constant-combinator']['constant-combinator'])
  part.name = 'oe-test-target-' .. level
  part.localised_name = 'Test support ' .. level
  part.fast_replaceable_group = nil
  part.collision_mask = {layers = {[part.name] = true}}
  data:extend{{type = 'collision-layer', name = part.name}, part}
end
-- The production planner now consumes Ctrl+J and replaces the belt cursor.
for action, key in pairs{plan = 'CONTROL + K', up = 'CONTROL + UP', down = 'CONTROL + DOWN'} do
  data:extend{{type = 'custom-input', name = 'oe-test-' .. action, key_sequence = key}}
end
for _, control in ipairs{'rotate', 'flip-horizontal', 'flip-vertical'} do
  data:extend{{type = 'custom-input', name = 'oe-test-' .. control,
    key_sequence = '', linked_game_control = control}}
end

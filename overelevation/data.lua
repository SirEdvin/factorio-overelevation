local function structure(name, order, steel, gears)
  data:extend{
    {type = 'item', name = name, icon = '__overelevation__/graphics/' .. name:sub(4) .. '.png',
      subgroup = 'belt', order = 'z[overelevation]-' .. order, stack_size = 100},
    {type = 'recipe', name = name, enabled = false, energy_required = 1,
      ingredients = {{type = 'item', name = 'steel-plate', amount = steel},
        {type = 'item', name = 'iron-gear-wheel', amount = gears}},
      results = {{type = 'item', name = name, amount = 1}}}
  }
end
structure('oe-support', 'a', 2, 2)
structure('oe-ramp', 'b', 4, 4)

local gates = mods['space-age'] and {'chemical', 'space', 'electromagnetic'}
  or {'chemical', 'production', 'utility'}
local packs = {{'automation-science-pack', 1}, {'logistic-science-pack', 1}}
for level = 1, settings.startup['oe-levels'].value do
  local gate = gates[level] .. '-science-pack'
  local prerequisites = {gate}
  local effects = {{type = 'nothing', effect_description = {'oe.unlock', tostring(level)}}}
  if level == 1 then
    effects[2] = {type = 'unlock-recipe', recipe = 'oe-support'}
    effects[3] = {type = 'unlock-recipe', recipe = 'oe-ramp'}
  else
    prerequisites[2] = 'oe-elevation-' .. (level - 1)
  end
  packs[#packs+1] = {gate, 1}
  data:extend{{type = 'technology', name = 'oe-elevation-' .. level,
    icon = '__overelevation__/graphics/elevation-' .. level .. '.png', icon_size = 256,
    localised_name = {'technology-name.oe-elevation'},
    localised_description = {'technology-description.oe-elevation', tostring(level)},
    effects = effects, prerequisites = prerequisites,
    unit = {count = 100 * 2^(level-1), time = 30, ingredients = table.deepcopy(packs)}}}
end

if mods['space-age'] then require('heated-platforms') end

local tool = table.deepcopy(data.raw['selection-tool']['selection-tool'])
tool.name = 'oe-planner'
tool.flags = {'only-in-cursor', 'not-stackable', 'spawnable'}
tool.icon, tool.icons, tool.icon_size = '__overelevation__/graphics/support.png', nil, 64
data:extend{tool, {type = 'custom-event', name = 'oe-join'}}
for action, key in pairs{plan = 'CONTROL + J', up = 'CONTROL + UP', down = 'CONTROL + DOWN',
    ['deck-up'] = 'CONTROL + SHIFT + UP', ['deck-down'] = 'CONTROL + SHIFT + DOWN'} do
  data:extend{{type = 'custom-input', name = 'oe-' .. action, key_sequence = key}}
end
for _, key in ipairs{'rotate', 'reverse-rotate', 'flip-horizontal', 'flip-vertical'} do
  data:extend{{type = 'custom-input', name = 'oe-' .. key, key_sequence = '', linked_game_control = key}}
end

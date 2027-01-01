-- Test-only collision carriers. A tower has one ground foot, not one per deck.
for level = 1, 3 do
  local layer = 'oe-test-deck-' .. level
  data:extend{{type = 'collision-layer', name = layer}}
  for _, kind in ipairs{'pipe', 'constant-combinator'} do
    local part = table.deepcopy(data.raw[kind][kind])
    part.name = layer .. '-' .. kind
    part.localised_name = {'entity-name.' .. kind}
    part.fast_replaceable_group = nil
    part.next_upgrade = nil
    part.collision_mask = {layers = {[layer] = true}}
    -- Three independent mouse targets within the same tile at zoom 1.
    local y = (2 - level) * 0.33
    part.selection_box = {{-0.48, y - 0.15}, {0.48, y + 0.15}}
    data:extend{part}
  end
end
-- 2.1.25 requires belt-to-belt collision. Only the tower needs a live belt;
-- the crossing over a ground belt uses a reservation instead.
local belt = table.deepcopy(data.raw['transport-belt']['transport-belt'])
belt.name = 'oe-test-deck-1-transport-belt'
belt.fast_replaceable_group = nil
belt.next_upgrade = nil
belt.related_underground_belt = nil
belt.collision_mask = {layers = {transport_belt = true, ['oe-test-deck-1'] = true}}
belt.selection_box = {{-0.48,0.18},{0.48,0.48}}
data:extend{belt}

local foot = table.deepcopy(data.raw['constant-combinator']['constant-combinator'])
foot.name = 'oe-test-foot'
foot.selectable_in_game = false
foot.fast_replaceable_group = nil
data:extend{foot}

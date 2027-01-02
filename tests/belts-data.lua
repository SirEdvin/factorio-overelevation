-- The worked crossing needs nine tiles between the two ramp anchors.
local tunnel = table.deepcopy(data.raw['underground-belt']['underground-belt'])
tunnel.name = 'oe-test-tunnel'
tunnel.max_distance = 9
tunnel.fast_replaceable_group = nil
tunnel.next_upgrade = nil
local water = table.deepcopy(data.raw.pipe.pipe)
water.name = 'oe-test-water'
water.fast_replaceable_group = nil
water.collision_mask = {layers = {['oe-test-water'] = true}}
data:extend{tunnel, {type = 'collision-layer', name = 'oe-test-water'}, water}

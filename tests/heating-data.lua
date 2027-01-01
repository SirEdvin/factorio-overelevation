-- The real-world component, not the private surface, must consume the heat.
local sensor = table.deepcopy(data.raw['arithmetic-combinator']['arithmetic-combinator'])
sensor.name = 'oe-test-heat'
sensor.collision_box = {{-0.35,-0.35},{0.35,0.35}}
sensor.selection_box = {{-0.5,-0.5},{0.5,0.5}}
sensor.energy_source = {type = 'void'}
sensor.fast_replaceable_group = nil
-- Space Age sets the source value in data-updates, after this test stage.
if mods['space-age'] then sensor.heating_energy = '10kW' end
data:extend{sensor}

local effects = {}
for i,kind in ipairs{'support','ramp'} do
  local basic = 'oe-'..kind
  local name = 'oe-heated-'..kind
  local item = table.deepcopy(data.raw.item[basic])
  item.name, item.order = name, item.order..'-heated'
  item.icon = '__overelevation__/graphics/heated-'..kind..'.png'
  data:extend{item, {type='recipe', name=name, enabled=false, energy_required=2,
    ingredients={{type='item',name=basic,amount=1}, {type='item',name='heat-pipe',amount=2*i-1},
      {type='item',name='lithium-plate',amount=1}}, results={{type='item',name=name,amount=1}}}}
  effects[i] = {type='unlock-recipe',recipe=name}
end
local packs = {}
for _,name in ipairs{'automation','logistic','chemical','space','cryogenic'} do
  packs[#packs+1] = {name..'-science-pack',1}
end
data:extend{{type='technology',name='oe-heated-platforms',prerequisites={'oe-elevation-1','cryogenic-science-pack'},
  icon='__overelevation__/graphics/heated-platforms.png',icon_size=256,effects=effects,
  unit={count=200,ingredients=packs,time=30}}}

-- Only Aquilo has one of each private level. No map links, discovery or
-- unlocks: association gives existing decks native freezing in place.
for level=1,3 do
  data:extend{{type='planet',name='oe-cold-'..level,hidden=true,hidden_in_factoriopedia=true,
    distance=60+level,orientation=.67,entities_require_heating=true,icon='__overelevation__/graphics/heated-support.png'}}
end

-- A pad heats only the entity over it. Only interiors of a completed
-- straight span have native contacts; never point them across the span.
for _,axis in ipairs{'pad','horizontal','vertical'} do
  local p = table.deepcopy(data.raw['heat-pipe']['heat-pipe'])
  p.name = 'oe-thermal-'..axis
  p.hidden, p.hidden_in_factoriopedia, p.selectable_in_game = true,true,false
  p.flags = {'not-on-map','not-deconstructable','not-blueprintable'}
  p.minable, p.fast_replaceable_group, p.next_upgrade = nil,nil,nil
  p.collision_mask, p.heating_radius = {layers={}},0
  p.connection_sprites, p.heat_glow_sprites, p.circuit_connector = nil,nil,nil
  p.heat_buffer.specific_heat = '10kJ'
  local contacts = p.heat_buffer.connections
  p.heat_buffer.connections = {}
  for _,port in ipairs(contacts) do
    if axis=='horizontal' and port.direction%8==4 or axis=='vertical' and port.direction%8==0 then
      table.insert(p.heat_buffer.connections,port)
    end
  end
  data:extend{p}
end

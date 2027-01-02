-- Production splitter and linked ramp, not the experimental circuit-gated
-- belt in heating.lua. Seed after the control freezes to exclude coasting.
local build = require('__overelevation__.construction')
local cold = script.active_mods['space-age'] ~= nil

local function setup()
  local s = game.create_surface('oe-cold-crossing')
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({0,0},2)
  s.force_generate_chunk_requests()
  if cold then game.planets.aquilo.associate_surface(s) end
  game.forces.player.technologies['oe-elevation-2'].research_recursive()
  local function put(name,pos)
    local e = s.create_entity{name=name,force='player',position=pos,direction=defines.direction.east,raise_built=true}
    assert(e and e.valid,name)
    return e
  end
  storage.ground = put('transport-belt',{.5,4.5})
  storage.receiver = put('transport-belt',{1.5,4.5})
  local plan = {source='splitter',level=1,target=2,x=.5,y=.5,direction=defines.direction.east,side=1,quality='normal'}
  for _,p in ipairs(assert(build.assembly(prototypes.mod_data['oe-catalogue'].data,plan))) do
    put(p.name,p.position)
  end
  local function at(level,name,pos)
    local deck = game.surfaces['oe-deck-'..s.index..'-'..level]
    return assert(deck.find_entity(name,pos),name)
  end
  storage.body = at(1,'oe-carrier-splitter',{.5,1})
  storage.body.splitter_output_priority = 'right'
  storage.mouth = at(1,'oe-mouth-transport-belt',{1.5,1.5})
  storage.tip = at(2,'oe-stop-transport-belt',{3.5,1.5})
end

local function count(e,item)
  local n = 0
  for i=1,e.get_max_transport_line_index() do n = n + e.get_transport_line(i).get_item_count(item) end
  return n
end

local function inspect(t,blocked)
  local ground = count(storage.ground,'iron-plate')
  local body = count(storage.body,'copper-plate')
  local mouth = count(storage.mouth,'iron-plate')
  local iron,copper = count(storage.tip,'iron-plate'),count(storage.tip,'copper-plate')
  log('OE_FREEZE t='..t..' ground='..ground..' body='..body..' mouth='..mouth..' tip='..iron..','..copper)
  assert(storage.ground.frozen == blocked and ground == (blocked and 1 or 0))
  if blocked then return body == 1 and mouth == 1 and iron == 0 and copper == 0 end
  return body == 0 and mouth == 0 and iron == 1 and copper == 1 and count(storage.receiver,'iron-plate') == 1
end

return function(t)
  if t == 1 then setup(); game.speed = 16 end
  if t == 1200 then
    assert(storage.ground.frozen == cold)
    assert(storage.ground.get_transport_line(1).insert_at_back('iron-plate'))
    assert(storage.mouth.get_transport_line(1).insert_at_back('iron-plate'))
    assert(storage.body.get_transport_line(1).insert_at_back('copper-plate'))
  elseif t == 1400 then game.speed = 1
  elseif t == 1500 then storage.before = inspect(t,cold)
  elseif t == 1501 then
    storage.after = inspect(t,cold)
    if cold then
      local pipe = assert(storage.ground.surface.create_entity{name='heat-pipe',position={-.5,.5},force='player',raise_built=true})
      pipe.temperature = 500
      for y=2,3 do
        for x=0,3 do
          local heater = assert(storage.ground.surface.create_entity{name='heat-pipe',position={x+.5,y+.5},force='player',raise_built=true})
          heater.temperature = 500
        end
      end
    end
    game.speed = 8
  elseif t == 2400 then
    local thawed = inspect(t,false)
    assert(storage.before and storage.after,'Unheated elevated splitter ramp moved cargo across the checkpoint')
    assert(thawed,'Heated elevated splitter ramp did not deliver both items')
  end
  return t == 1500 or t == 2400
end

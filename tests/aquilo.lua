-- Production assemblies on a real cold surface, including two heated
-- members on the same footing and a parallel span one tile away.
local build = require('__overelevation__.construction')
local case = require('case')
local items = {'iron-plate','copper-plate'}
local function put(name,x,y,d)
  local e = storage.s.create_entity{name=name,position={x+.5,y+.5},direction=d or 4,
    force='player',raise_built=true}
  assert(e and e.valid,name)
  return e
end
local function at(level,name,x,y)
  local d = game.surfaces['oe-deck-'..storage.s.index..'-'..level]
  return assert(d.find_entity(name,{x+.5,y+.5}),name..' '..x..','..y)
end
local function feed(x,y)
  local pipe=put('heat-pipe',x,y)
  pipe.temperature=105
  return pipe
end
local function setup(player)
  local s=game.create_surface('oe-aquilo-test')
  storage.s=s
  s.generate_with_lab_tiles=true;s.request_to_generate_chunks({0,0},2);s.force_generate_chunk_requests()
  game.planets.aquilo.associate_surface(s)
  s.always_day=true
  local f=game.forces.player
  f.technologies['oe-elevation-2'].research_recursive()
  f.technologies['oe-heated-platforms'].research_recursive()
  if player then
    player.set_controller{type=defines.controllers.god}
    player.teleport({4.5,.5},s); player.zoom=1;player.game_view_settings.show_entity_info=false
  end
  local t={source='splitter',level=1,target=2,x=.5,y=.5,direction=4,side=1,quality='normal',heated=true}
  for _,p in ipairs(assert(build.assembly(prototypes.mod_data['oe-catalogue'].data,t))) do
    put(p.name,p.position.x-.5,p.position.y-.5)
  end
  local function line(level,x,y,n,pipe,skip)
    local suffix=level..'-'..level..'-'
    for i=skip or 0,n do
      local a,b,d=x+(pipe and 0 or i),y+(pipe and i or 0),pipe and 8 or 4
      local anchor=i==0 or i==n
      if anchor then
        local e=put('oe-part-'..suffix..'oe-heated-support',a,b,d)
        if a==9 and b==1 and not pipe then storage.upper=e end
      end
      put('oe-insulated-'..(anchor and 'node-' or 'part-')..suffix..(pipe and 'pipe' or 'transport-belt'),a,b,d)
    end
  end
  line(2,3,1,6,false,1)
  line(2,3,player and 4 or 2,6,false)
  line(1,9,-4,5,true)
  -- A second heated water span loses its supply independently. This one
  -- must freeze wet, not merely keep flowing while the belt above cools.
  line(1,-6,-4,5,true)
  storage.wet=at(1,'oe-fluid-1-pipe',-6,-4)
  storage.wetEnd=at(1,'oe-fluid-1-pipe',-6,1)
  storage.wetSource=feed(-7,-4)
  storage.wetSource.temperature=46
  storage.body=at(1,'oe-carrier-splitter',0,.5)
  storage.body.splitter_output_priority='right'
  local control=storage.body.get_or_create_control_behavior()
  control.set_input_side=true
  control.input_right_condition={first_signal={type='virtual',name='signal-A'},comparator='>',constant=17}
  storage.mouth=at(1,'oe-mouth-transport-belt',1,1)
  storage.tip=at(2,'oe-stop-transport-belt',9,1)
  storage.near=at(2,'oe-stop-transport-belt',9,player and 4 or 2)
  storage.water=at(1,'oe-fluid-1-pipe',9,-4)
  storage.lower=at(1,'oe-fluid-1-pipe',9,1)
  storage.ground={}
  for x=0,9 do
    storage.ground[x+1]=put('transport-belt',x,6)
    feed(x,7)
  end
  storage.n={{0,0},{0,0}}
  storage.sent={{0,0},{0,0}}
end
local function capture(p,name)
  assert(not p.game_view_settings.show_entity_info)
  game.take_screenshot{player=p,surface=storage.s,position={4.5,.5},resolution={576,384},zoom=1,
    show_gui=false,show_entity_info=false,force_render=true,path=name..'.png'}
end
local function frozen()
  for _,e in ipairs{storage.body,storage.mouth,storage.tip,storage.near} do assert(e.frozen,e.name) end
  assert(storage.body.get_transport_line(1).get_item_count(items[2])==1)
  assert(storage.mouth.get_transport_line(1).get_item_count(items[1])==1)
end
local function water()
  assert(not storage.lower.frozen and not storage.water.frozen)
  local f=assert(storage.lower.get_fluid_segment_fluid(1))
  assert(f.name=='water' and math.abs(f.amount-417)<.001 and math.abs(f.temperature-47)<.001)
end
-- Count the source and every receiving buffer, not just the feeder's
-- temperature drop (which also includes filling the cold structure).
local function energy()
  local function joules(e) return e.temperature*e.prototype.heat_buffer_prototype.specific_heat end
  local total=joules(storage.source)
  for i=1,2 do
    local deck=game.surfaces['oe-deck-'..storage.s.index..'-'..i]
    for _,pad in pairs(deck.find_entities_filtered{area={{-1,0},{10,2}},type='heat-pipe'}) do
      -- Exclude the independently fed pipe on the shared footing.
      if not (i==1 and pad.position.x>8) then total=total+joules(pad) end
    end
  end
  local ground=0
  for _,e in pairs(storage.s.find_entities_filtered{area={{0,7},{10,8}},type='heat-pipe'}) do ground=ground+joules(e) end
  return total,ground
end
local function step(t,player)
  if t==1 then setup(player);game.speed=player and 4 or 64 end
  if t==1200 then
    assert(storage.body.frozen and storage.lower.frozen and storage.near.frozen)
    if player then capture(player,'cold') end
  elseif t==1240 then storage.source=feed(-1,0)
  elseif t==2100 then
    assert(not storage.tip.frozen and not storage.body.frozen and not storage.mouth.frozen,'Cold incline')
    assert(storage.lower.frozen and storage.near.frozen,'Heat leaked')
    storage.pipe=feed(8,-4)
    assert(not storage.wetEnd.frozen)
    assert(storage.wet.insert_fluid{name='water',amount=301,temperature=35}==301)
    storage.wetSource.destroy()
    storage.before,storage.control=energy()
  elseif t==3000 then
    assert(not storage.lower.frozen and storage.near.frozen)
    assert(storage.water.insert_fluid{name='water',amount=417,temperature=47}==417)
    water()
    if player then capture(player,'hot') end
  elseif t==4500 then
    -- The engine charges native heat users in batches. Bound sampling
    -- skew to ten ticks over 40 seconds (well below a second mouth).
    local total,ground=energy()
    local delta,reference=storage.before-total,storage.control-ground
    log('OE_ENERGY raised='..delta..' ground='..reference)
    -- Nine paid belt positions (including the linked pair) and one splitter.
    local belt=prototypes.entity['transport-belt'].heating_energy
    assert(math.abs(delta/(9*belt+prototypes.entity.splitter.heating_energy)-2400)<10)
    assert(math.abs(reference/(10*belt)-2400)<10)
    if player then return true end
    assert(storage.source.destroy())
  elseif t==15000 then
    water()
    assert(storage.body.frozen and storage.mouth.frozen and storage.tip.frozen,'Did not cool')
    assert(storage.body.get_transport_line(1).insert_at_back(items[2]))
    assert(storage.mouth.get_transport_line(1).insert_at_back(items[1]))
    game.speed=1
  elseif t==15100 or t==15101 then
    frozen();water()
    local held=0
    for y=-4,1 do
      local e=at(1,'oe-fluid-1-pipe',-6,y)
      assert(e.frozen,'Wet span did not cool')
      local f=e.get_fluid(1)
      if f then assert(f.name=='water' and math.abs(f.temperature-35)<.001);held=held+f.amount end
    end
    assert(math.abs(held-301)<.001,held)
    if t==15101 then feed(-7,-4) end
    log('OE_COLD '..t..' held=2 water=417')
    -- Restore from the upper receiver, against belt travel. The feed
    -- must cross the heated span and ramp to thaw the lower splitter.
    if t==15101 then storage.source=feed(10,1);game.speed=32 end
  elseif t==16100 then
    assert(not storage.tip.frozen and not storage.mouth.frozen and not storage.body.frozen)
    assert(storage.near.frozen)
    local f=assert(storage.wetEnd.get_fluid_segment_fluid(1))
    assert(f.name=='water' and math.abs(f.amount-301)<.001 and math.abs(f.temperature-35)<.001)
    for _,item in ipairs(items) do
      assert(storage.tip.get_transport_line(1).remove_item{name=item,count=2}+
        storage.tip.get_transport_line(2).remove_item{name=item,count=2}==1,item)
    end
    local ctrl=storage.body.get_control_behavior()
    assert(storage.body.splitter_output_priority=='right' and ctrl.set_input_side and ctrl.input_right_condition.constant==17)
  elseif t==18700 then
    for lane=1,2 do
      local a,b=storage.n[1][lane],storage.n[2][lane]
      log('OE_THAW lane='..lane..' elevated='..a..' ground='..b)
      assert(a==225 and b==225 and a==storage.sent[1][lane] and b==storage.sent[2][lane])
    end
    water();assert(storage.upper.destroy{raise_destroy=true});water()
    assert(storage.near.frozen)
  end
  if player and t>2700 and t<3000 and t%16==0 then
    for lane,item in ipairs(items) do storage.mouth.get_transport_line(lane).insert_at_back(item) end
  end
  if t>16100 and t<18700 then
    for i,row in ipairs{{storage.mouth,storage.tip},{storage.ground[1],storage.ground[10]}} do
      for lane,item in ipairs(items) do
        -- Give both controls identical arrivals, not an extra initial
        -- stack in the linked input's longer insertion window.
        if t<=17900 and (t-16100)%8==1 then
          assert(row[1].get_transport_line(lane).insert_at_back(item))
          storage.sent[i][lane]=storage.sent[i][lane]+1
        end
        storage.n[i][lane]=storage.n[i][lane]+row[2].get_transport_line(lane).remove_item{name=item,count=1}
      end
    end
  end
  return t==15100 or t==18700
end
return function(t)
  if not script.active_mods['space-age'] then return t==2 or t==4 end
  if case.client then
    if not t then return end
    storage.age=(storage.age or 0)+1
    return step(storage.age,t)
  end
  return step(t)
end

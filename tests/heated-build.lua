-- Rotate a real heated blueprint into a network stocked with ordinary
-- hardware only. No heated payment or reservation before the unlock.
local build=require('__overelevation__.construction')
local c=prototypes.mod_data['oe-catalogue'].data
local support,ramp='oe-heated-support','oe-heated-ramp'
local function setup()
  local s=game.create_surface('oe-heated-build')
  storage.s=s
  s.generate_with_lab_tiles=true;s.request_to_generate_chunks({0,0},2);s.force_generate_chunk_requests()
  local f=game.forces.player
  f.technologies['oe-elevation-2'].research_recursive()
  f.chart(s,{{-32,-32},{32,32}})
  local author=game.create_force('author')
  local plan={source='splitter',x=-14.5,y=.5,level=1,target=2,direction=4,side=1,heated=true,quality='normal'}
  local pieces=assert(build.assembly(c,plan))
  assert(#pieces==6 and pieces[1].item==support and pieces[3].item==ramp)
  for _,p in ipairs(pieces) do
    assert(s.create_entity{name=p.name,position=p.position,force=author,direction=4})
  end
  local inv=game.create_inventory(1)
  storage.inv=inv
  assert(inv[1].set_stack('blueprint'))
  inv[1].create_blueprint{surface=s,area={{-16,-1},{-10,3}},force=author}
  assert(#inv[1].get_blueprint_entities()==6)
  storage.port=assert(s.create_entity{name='roboport',position={0,0},force=f})
  storage.chest=assert(s.create_entity{name='storage-chest',position={3.5,.5},force=f})
  assert(storage.port.get_inventory(defines.inventory.roboport_robot).insert{name='construction-robot',count=10}==10)
  for item,n in pairs{['oe-ramp']=1,['oe-support']=1,splitter=1,['transport-belt']=3} do
    assert(storage.chest.insert{name=item,count=n}==n)
  end
end
local function paste()
  storage.inv[1].build_blueprint{surface=storage.s,position={12,2},direction=4,force='player',raise_built=true}
end
local function check(pending,paid)
  local s=storage.s
  local parts=s.find_entities_filtered{force='player',type={'simple-entity-with-owner','container'},area={{7,-4},{20,8}}}
  local ghosts=s.find_entities_filtered{force='player',type='entity-ghost'}
  assert(#ghosts==pending and #parts==paid,'ghosts='..#ghosts..' built='..#parts)
  for _,e in pairs(ghosts) do assert(c.parts[e.ghost_name].heated) end
  for _,e in pairs(parts) do assert(c.parts[e.name].heated and e.direction==8) end
  assert(storage.chest.get_item_count('oe-support')==1 and storage.chest.get_item_count('oe-ramp')==1)
  return parts
end
local function hand(p)
  p.set_controller{type=defines.controllers.god};p.teleport({1,13},storage.s)
  local inv=p.get_main_inventory();inv.clear()
  local t={level=1,target=1,source='transport-belt',quality='normal',x=4.5,y=13.5,start={x=.5,y=13.5},direction=4,heated=true}
  local bill,err=build.plan(p,t)
  assert(not err and #bill==7)
  assert(inv.insert{name=support,count=2}==2 and inv.insert{name='transport-belt',count=5}==5)
  t.heated=false
  assert(not build.commit(p,t,bill) and inv.get_item_count()==7)
  t.heated=true
  assert(build.commit(p,t,bill) and inv.get_item_count()==0)
  -- Extend from a paid heated anchor with an ordinary one; no repricing.
  t.start.x,t.x,t.heated=4.5,7.5,false
  local ext,why=build.plan(p,t)
  assert(not why and #ext==4,serpent.line(why))
  for _,spec in ipairs(ext) do assert(spec.item~=support) end
  local area={{-1,12},{6,15}}
  local foot=assert(storage.s.find_entity('oe-part-1-1-oe-heated-support',{.5,13.5}))
  assert(p.mine_entity(foot) and inv.get_item_count(support)==1)
  t.start.x,t.x,t.heated=.5,4.5,true
  local repair,problem=build.plan(p,t)
  assert(not problem and #repair==1 and repair[1].item==support and build.commit(p,t,repair))
  for _,e in pairs(storage.s.find_entities_filtered{area=area,type='simple-entity-with-owner'}) do assert(p.mine_entity(e)) end
  assert(inv.get_item_count(support)==2 and inv.get_item_count('transport-belt')==5 and inv.get_item_count()==7)
  p.clear_cursor();assert(p.cursor_stack.set_stack(storage.inv[1]))
  p.build_from_cursor{position={12,14},direction=4,flip_horizontal=true,skip_fog_of_war=true}
  local ghosts=storage.s.find_entities_filtered{area={{6,8},{18,19}},type='entity-ghost'}
  assert(#ghosts==6,#ghosts)
  for _,e in pairs(ghosts) do assert(c.parts[e.ghost_name].heated);e.destroy() end
  p.clear_cursor()
end
return function(t)
  if not script.active_mods['space-age'] then return t==2 or t==4 end
  if t==1 then setup();game.speed=16 end
  storage.port.energy=100000000
  if t==120 then
    paste();check(0,0)
    assert(storage.chest.get_item_count()==6)
    game.forces.player.technologies['oe-heated-platforms'].research_recursive()
    check(0,0);paste();check(6,0)
  elseif t==1900 then game.speed=1
  elseif t==2000 or t==2001 then
    check(2,4)
    if t==2001 then
      for _,item in ipairs{support,ramp} do assert(storage.chest.insert{name=item,count=1}==1) end
      game.speed=16
    end
  elseif t==4300 then
    local parts=check(0,6)
    assert(storage.chest.get_item_count()==2)
    for _,e in pairs(parts) do assert(e.order_deconstruction('player')) end
  elseif t==6700 then
    check(0,0)
    assert(storage.chest.get_item_count(support)==1 and storage.chest.get_item_count(ramp)==1)
    assert(storage.chest.get_item_count()==8)
    hand(game.get_player(1))
    storage.inv.destroy()
    log('OE_HEATED_BUILD locked=6 partial=4 paid=6 refunded=6 hand=7 flipped=6')
  end
  return t==2000 or t==6700
end

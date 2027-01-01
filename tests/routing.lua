-- Exercise the planner's actual geometry and payment functions from the ZIP.
-- The cold process supplies a player; the warm side leaves a ghost crossing.
local build = require('__overelevation__.construction')
local east, south = defines.direction.east, defines.direction.south
local limit = require('case').preset == 'short' and 4 or 10
local belt, pipe, fast = 'transport-belt', 'pipe', 'fast-transport-belt'
local function plan(source, level, x, y, dx, dy, target)
  return {source = source, level = level, target = target or level, quality = 'normal',
    direction = east, side = 1, start = {x=x+.5, y=y+.5}, x=x+.5+dx, y=y+.5+dy}
end

local function inspect(player, t, count, feet)
  local parts, why, cells = build.plan(player, t)
  assert(not why, serpent.line(t) .. ' ' .. serpent.line(why))
  local total = 0
  for _, p in ipairs(parts) do if p.item == 'oe-support' then total = total+1 end end
  assert(#parts == count and total == feet, serpent.line(t) .. ' bill=' .. #parts .. ' feet=' .. total)
  return parts, cells
end

local function place(p, t, n, feet)
  local parts = inspect(p,t,n,feet)
  assert(build.commit(p,t,parts))
end

local function rejected(p, t)
  local before = p.get_main_inventory().get_item_count()
  local count = p.surface.count_entities_filtered{force = p.force}
  local parts, why = build.plan(p,t)
  assert(why and why[1] == 'oe.blocked', 'Expected conflict: ' .. serpent.line(t))
  assert(not build.commit(p,t,parts))
  assert(before == p.get_main_inventory().get_item_count() and count == p.surface.count_entities_filtered{force=p.force})
end

local function run(p, s)
  p.set_controller{type=defines.controllers.god}
  assert(p.teleport({0,0}, s))
  local inv = p.get_main_inventory()
  inv.clear()
  for _, item in ipairs{belt,fast,pipe,'oe-support','oe-ramp','splitter'} do
    assert(inv.insert{name=item,count=200} == 200)
  end
  local function put(name,x,y)
    local spec = {name=name, position={x+.5,y+.5}, force=p.force}
    assert(s.can_place_entity(spec),name)
    return (assert(s.create_entity(spec)))
  end
  assert(storage.ghost.valid)
  rejected(p, plan(pipe,1,-2,-24,4,0))
  assert(storage.ghost.valid)
  assert(storage.ghost.destroy())
  for i, source in ipairs{belt,fast,pipe} do
    inspect(p,plan(source,i,-20,-20,limit,0),limit+3,2)
    inspect(p,plan(source,i,-20,-20,limit+1,0),limit+5,3)
    local _, cells = inspect(p,plan(source,i,-20,-20,2,2),8,3)
    assert(cells[3].anchor and cells[3].direction == south)
  end
  local route = plan(belt,1,-20,-20,limit+1,0)
  local old = inspect(p,route,limit+5,3)
  put('wooden-chest',-20+limit,-20)
  local _, moved = inspect(p,route,limit+5,3)
  assert(moved[limit].anchor, 'Expected fallback one tile earlier')
  local stock = inv.get_item_count()
  assert(not build.commit(p,route,old) and inv.get_item_count()==stock)
  for x=1,limit-1 do put('wooden-chest',-20+x,-20) end
  rejected(p,route)
  log('OE_SPACING limit=' .. limit .. ' exact=2 longer=3 stale=0')

  for i, source in ipairs{belt,pipe} do
    local y = -14+i*5
    place(p,plan(source,1,-2,y,4,0),7,2)
    local e = assert(s.find_entity('oe-part-1-1-' .. source,{.5,y+.5}))
    for _, other in ipairs{belt,pipe} do
      rejected(p,plan(other,1,0,y-2,0,4))
      assert(e.valid and e.direction==east)
    end
    place(p,plan(source,1,2,y,2,0),3,1)
    place(p,plan(source,1,-2,y,4,0),0,0)
    local top = plan(pipe,3,0,y,0,0)
    place(p,top,2,1)
    place(p,plan(belt,2,0,y,0,0),2,1)
    assert(e.valid and not s.can_place_entity{name='wooden-chest',position={.5,y+.5}})
    for _, l in ipairs{2,3} do
      local prefix = 'oe-part-' .. l .. '-' .. l .. '-'
      assert(s.find_entity(prefix .. 'oe-support',{.5,y+.5}).destroy())
      assert(s.can_place_entity{name='wooden-chest',position={.5,y+.5}} == (l==3))
    end
  end
  put('wooden-chest',-4,0)
  rejected(p,plan(pipe,3,-4,0,0,0))
  log('OE_CROSSINGS pairs=4 shared-foot=ok')
  -- The shared-foot collision mask alone does not reject another member
  -- on the very same deck. Check a stale ghost forced past the build event.
  local foot = put('oe-part-1-1-oe-support',-10,15)
  local function duplicate(raised)
    return s.create_entity{name='entity-ghost',inner_name=foot.name,position=foot.position,
      direction=foot.direction,force=p.force,raise_built=raised}
  end
  local denied = duplicate(true)
  assert(not denied or not denied.valid,'Duplicate foot requested')
  local stale = assert(duplicate(false))
  local _, extra = stale.revive{raise_revive=true}
  assert(foot.valid and (not extra or not extra.valid),'Duplicate foot installed')
  if stale.valid then stale.destroy() else
    local spill = s.find_entities_filtered{type='item-entity'}
    assert(#spill==1 and spill[1].stack.name=='oe-support' and spill[1].stack.count==1)
    spill[1].destroy()
  end
  assert(s.count_entities_filtered{position=foot.position,name=foot.name}==1)
  log('OE_CONFLICT preserved=1 duplicate=0')
  for i, source in ipairs{belt,pipe} do
    local y = i*6
    local ground = put('transport-belt',7,y)
    assert(ground.get_transport_line(1).insert_at_back('iron-plate'))
    -- The second north end now also reaches the previous south end at y=8.
    place(p,plan(pipe,1,7,y-2,0,4),i==2 and 8 or 7,2)
    if i==2 then
      local a=s.find_entity('oe-fluid-1-pipe',{7.5,8.5})
      assert(a.get_fluid_segment_id(1)==s.find_entity('oe-fluid-1-pipe',{7.5,14.5}).get_fluid_segment_id(1))
    end
    for j=0,5 do
      local a = j < 3 and j or 6-j
      local b = j < 3 and a+1 or a-1
      place(p,plan(source,a,j*3,y,0,0,b),4,0)
      for x=0,2 do
        local pos = {j*3+x+.5,y+.5}
        local prefix = 'oe-part-' .. a .. '-' .. b .. '-'
        assert(s.find_entity(prefix .. source,pos))
        if x==1 then assert(s.find_entity(prefix .. 'oe-ramp',pos)) end
        for _, level in ipairs{a,b} do
          if level>0 then rejected(p,plan(pipe,level,j*3+x,y,0,0)) end
        end
      end
    end
    assert(ground.valid and ground.get_transport_line(1).get_item_count('iron-plate') == 1)
  end
  assert(s.count_entities_filtered{type='entity-ghost'} == 0)
  log('OE_RAMPS up=9 down=9 sources=2')

  -- The outer tiles of the slopes, not extra feet on the flat, are the
  -- anchors of the design's x=5..14 crossing. Only their open ends join.
  for i, source in ipairs{belt,pipe} do
    local y = 16+i*4
    for _, step in ipairs{{0,0,1},{3,1,2},{14,2,1},{17,1,0}} do
      local automatic = source==pipe and limit>=9 and step[1]==14
      place(p,plan(source,step[2],step[1],y,0,0,step[3]),automatic and 12 or 4,0)
    end
    rejected(p,plan(source,2,4,y,10,0))
    rejected(p,plan(source,2,5,y,0,2))
    rejected(p,plan(source,1,5,y,9,0))
    if source == belt then rejected(p,plan(source,2,14,y,-9,0)) end
    local stock = inv.get_item_count(source)
    local extra = limit == 4 and 2 or 0
    local due = source==pipe and limit>=9 and 0 or 8
    place(p,plan(source,2,5,y,9,0),due+extra,extra)
    assert(inv.get_item_count(source) == stock-due)
    place(p,plan(source,2,5,y,9,0),0,0)
    if source == belt then
      local mouth = assert(s.find_entity('oe-mouth-transport-belt',{.5,y+.5}))
      assert(mouth.linked_belt_neighbour)
      local upper = mouth.linked_belt_neighbour.surface.find_entity('oe-mouth-transport-belt',{3.5,y+.5})
      local deck = upper.linked_belt_neighbour.surface
      for x=6,13 do assert(deck.find_entity('oe-carrier-transport-belt',{x+.5,y+.5}),x) end
    else
      local inlet = assert(s.find_entity('oe-outlet-4-pipe',{.5,y+.5}))
      local outlet = assert(s.find_entity('oe-outlet-2-pipe',{19.5,y+.5}))
      assert(inlet.get_fluid_segment_id(1)==outlet.get_fluid_segment_id(1))
      assert(inlet.get_fluid_segment_capacity(1)==20*prototypes.entity.pipe.fluid_capacity)
    end
    log('OE_BRIDGE ' .. source .. ' reused=2 flat=8 supports=' .. extra)
  end

  -- Pay only the missing components on an explicit second pass. A robot
  -- replacing the ghost between preview and click invalidates the quote.
  for i, t in ipairs{plan(belt,1,-17,0,3,0), plan(pipe,1,-17,4,0,0,2),
      plan('splitter',1,-17,8,0,0,2)} do
    inv.clear()
    local first = inspect(p,t,i==2 and 4 or 6,i==1 and 2 or i==3 and 1 or 0)
    local paid = i==1 and 'oe-support' or i==2 and pipe or 'splitter'
    assert(inv.insert{name=paid,count=1} == 1)
    assert(build.commit(p,t,first) and inv.get_item_count()==0)
    local function ghosts() return s.find_entities_filtered{type='entity-ghost'} end
    assert(#ghosts() == #first-1)
    local again = inspect(p,t,#first-1,i==2 and 0 or 1)
    assert(build.commit(p,t,again) and #ghosts() == #again)
    local ghost = ghosts()[1]
    local _, real = ghost.revive{raise_revive=true}
    assert(real and real.valid)
    local rest = build.plan(p,t)
    assert(#rest == #first-2)
    for _, part in ipairs(rest) do assert(inv.insert{name=part.item,count=1} == 1) end
    assert(not build.commit(p,t,again) and inv.get_item_count() == #rest)
    assert(build.commit(p,t,rest) and inv.get_item_count() == 0)
    assert(#ghosts() == 0 and real.valid)
    place(p,t,0,0)
    log('OE_REFILL source=' .. t.source .. ' total=' .. #first .. ' manual=' .. #rest)
  end
end

return function(step, warm)
  if step == 1 then
    assert(prototypes.mod_data['oe-catalogue'].data.span == limit)
    local s = game.create_surface('oe-routing')
    s.generate_with_lab_tiles = true
    s.request_to_generate_chunks({0,0},2)
    s.force_generate_chunk_requests()
    game.forces.player.technologies['oe-elevation-3'].research_recursive()
    storage.s = s
    storage.ghost = assert(s.create_entity{name='entity-ghost',inner_name='oe-part-1-1-transport-belt',
      force='player',position={.5,-23.5},direction=south})
  elseif not warm then
    run(assert(game.get_player(1)),storage.s)
    return true
  end
  return step == 20
end

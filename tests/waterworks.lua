local build = require('__overelevation__.construction')
local views = require('__overelevation__.views')
local function put(name,x,y,d)
  return (assert(storage.s.create_entity{name=name,position={x+.5,y+.5},direction=d or 4,
    force='player',raise_built=true},name))
end
local function anchor(x,y,item,level)
  local prefix = (level or 1)..'-'..(level or 1)..'-'
  put('oe-part-'..prefix..'oe-support',x,y)
  return put('oe-node-'..prefix..(item or 'pipe'),x,y)
end
local function native(x,y,id,level)
  return (assert(storage.s.find_entity('oe-fluid-'..(level or 1)..'-'..(id or 'pipe'),{x+.5,y+.5}),x..','..y))
end
local function net(e) return e.get_fluid_segment_id(1) end
local function picture(x,y,key,preview)
  local found=0
  for _,o in pairs(rendering.get_all_objects(preview and script.mod_name or 'overelevation')) do
    if o.surface==storage.s and o.type=='sprite' and o.sprite:sub(1,8)=='oe-pipe-' and
        (o.players~=nil)==preview then
      local pos=o.target.position
      if pos.x==x+.5 and pos.y==y+.5-17/32 then
        assert(o.sprite=='oe-pipe-'..key..'-pipe',o.sprite..' expected '..key)
        if preview then assert(#o.players==1 and o.players[1]==game.get_player(1)) end
        found=found+1
      end
    end
  end
  assert(found==1,'Expected one '..key..' at '..x..','..y..', got '..found)
end
local function quote(p,x,y,source,expected)
  local t={source=source or 'pipe',quality='normal',level=1,target=1,x=x+.5,y=y+.5,direction=4}
  local bill,err,preview=build.plan(p,t)
  assert(not err,serpent.line(err))
  local count={}
  for _,row in ipairs(bill) do count[row.item]=(count[row.item] or 0)+1 end
  assert(serpent.line(count,{sortkeys=true})==serpent.line(expected,{sortkeys=true}),
    x..','..y..' got '..serpent.line(count)..' expected '..serpent.line(expected))
  return bill,t,preview
end
local function place(p,x,y,source,expected)
  local bill,t=quote(p,x,y,source,expected)
  assert(build.commit(p,t,bill))
end
local function cross(p,inv)
  local tips={}
  for _,xy in ipairs{{0,-4},{4,0},{0,4},{-4,0},{8,0}} do
    anchor(xy[1],xy[2]);tips[#tips+1]=native(xy[1],xy[2])
  end
  local bill,t,cells=quote(p,0,0,nil,{pipe=13,['oe-support']=1})
  assert(#bill.contacts==4 and #cells==17)
  t.drawings={}
  views.preview(p,t,bill,prototypes.mod_data['oe-catalogue'].data,cells)
  picture(0,0,'cross',true)
  picture(0,-2,'straight_vertical',true)
  for _,obj in ipairs(t.drawings) do obj.destroy() end
  assert(inv.insert{name='oe-support',count=1}==1 and inv.insert{name='pipe',count=1}==1)
  assert(build.commit(p,t,bill) and inv.get_item_count()==0)
  local hub=native(0,0)
  picture(0,0,'straight_vertical_single',false)
  assert(hub.insert_fluid{name='water',amount=75,temperature=25}==75)
  assert(storage.s.count_entities_filtered{type='entity-ghost'}==12)
  for _,tip in ipairs(tips) do assert(net(tip)~=net(hub) and not tip.get_fluid_segment_fluid(1)) end
  local unpaid=quote(p,0,0,nil,{pipe=12})
  assert(inv.insert{name='pipe',count=12}==12 and build.commit(p,t,unpaid))
  assert(inv.get_item_count()==0 and storage.s.count_entities_filtered{type='entity-ghost'}==0)
  for i,tip in ipairs(tips) do assert((net(tip)==net(hub))==(i<=4),i) end
  assert(hub.get_fluid_segment_capacity(1)==1700 and hub.get_fluid_segment_fluid(1).amount==75)
  picture(0,0,'cross',false)
  picture(0,-4,'ending_down',false)
  picture(4,0,'ending_left',false)
  picture(0,2,'straight_vertical',false)
  picture(-2,0,'straight_horizontal',false)
  log('OE_CROSS contacts=4 missing=12 isolated=5 completed=4 held=75')
  assert(hub.extract_fluid{name='water',amount=75}==75)
  for _,point in ipairs{{0,-1,'t_down'},{1,0,'corner_down_left'},{0,1,'ending_left'},{-1,0,'straight_vertical_single'}} do
    local tile=assert(storage.s.find_entity('oe-part-1-1-pipe',{point[1]+.5,point[2]+.5}))
    assert(p.mine_entity(tile))
    picture(0,0,point[3],false)
  end
  inv.clear()
end
local function blocked(p,inv)
  anchor(24,-11);anchor(28,0,'bundle-sealed');anchor(32,0);anchor(24,4,nil,2);anchor(20,0)
  put('oe-part-1-1-pipe',22,0,8)
  local bill,t=quote(p,24,0,nil,{pipe=1,['oe-support']=1})
  assert(not bill.contacts)
  assert(inv.insert{name='pipe',count=1}==1 and inv.insert{name='oe-support',count=1}==1)
  assert(build.commit(p,t,bill) and inv.get_item_count()==0)
  assert(native(24,0).get_fluid_segment_capacity(1)==100)
  assert(storage.s.count_entities_filtered{type='entity-ghost'}==0)
  log('OE_BARRIERS distance=11 restricted=1 wrong-level=1 span=1 extras=0')
end
local function mixed(p,inv)
  for i=0,7 do
    local n=i%2==0 and 8 or 7
    local reverse=i%4>=2
    local x,y=24*(i%4)-36,20+16*math.floor(i/4)
    local function pos(k) return x+(i<4 and k or 0),y+(i<4 and 0 or k) end
    local ax,ay=pos(0)
    local bx,by=pos(n)
    if reverse then anchor(bx,by,'bundle-wide') else anchor(ax,ay) end
    local plain,wide=math.floor(n/2)+1,math.ceil(n/2)
    local cost={pipe=plain-(reverse and 0 or 1),['bundle-wide']=wide-(reverse and 1 or 0),['oe-support']=1}
    for id,k in pairs(cost) do assert(inv.insert{name=id,count=k}==k) end
    if reverse then place(p,ax,ay,'pipe',cost) else place(p,bx,by,'wide-pipe',cost) end
    assert(inv.get_item_count()==0)
    local first=native(ax,ay)
    for j=0,n do
      local u,v=pos(j)
      local tile=native(u,v,j<plain and 'pipe' or 'wide-pipe')
      assert(net(tile)==net(first) and tile.get_fluid_capacity(1)==(j<plain and 100 or 375))
    end
    assert(first.get_fluid_segment_capacity(1)==100*plain+375*wide)
    log('OE_MIX case='..i..' interiors='..(plain-1)..'/'..(wide-1)..' volume='..first.get_fluid_segment_capacity(1))
  end
end
local function edits(p,inv)
  local s=storage.s
  local function stock(id,n) assert(inv.insert{name=id,count=n}==n) end
  local function foot(x,y) return (assert(s.find_entity('oe-part-1-1-oe-support',{x+.5,y+.5}))) end
  local function ghosts() return s.count_entities_filtered{type='entity-ghost'} end
  local x,y=-36,20
  local a,b=native(x,y),native(x+8,y,'wide-pipe')
  local keep=assert(s.find_entity('oe-part-1-1-pipe',{x+1.5,y+.5}))
  stock('oe-support',1);stock('bundle-wide',2)
  place(p,x+4,y,'wide-pipe',{['oe-support']=1,['bundle-wide']=2})
  assert(keep.valid and net(a)==net(b) and a.get_fluid_segment_capacity(1)==2550)
  assert(inv.get_item_count()==2 and inv.get_item_count('pipe')==2)
  assert(p.mine_entity(foot(x+4,y)))
  assert(inv.get_item_count('oe-support')==1 and inv.get_item_count('bundle-wide')==2)
  assert(ghosts()==2 and net(a)~=net(b) and inv.get_item_count('pipe')==2)
  place(p,x,y,'pipe',{pipe=2})
  assert(keep.valid and ghosts()==0 and net(a)==net(b) and a.get_fluid_segment_capacity(1)==2000)
  log('OE_REPRICE old=2000 split=2550 refund=2 ghosts=2 restored=2000')
  inv.clear()
  for i=1,3 do
    local y=-16*i
    local n=i==2 and 6 or 4
    anchor(-n,y);anchor(n,y)
    stock('oe-support',1);stock('pipe',n*2-1)
    place(p,0,y,nil,{pipe=n*2-1,['oe-support']=1})
    local l,r=native(-n,y),native(n,y)
    assert(net(l)==net(r))
    local mid=foot(0,y)
    if i==3 then
      assert(mid.order_deconstruction(p.force))
      assert(s.find_entity('oe-node-1-1-pipe',{.5,y+.5}).order_deconstruction(p.force))
    end
    assert(p.mine_entity(mid) and not mid.valid)
    assert((net(l)==net(r))==(i==1) and ghosts()==0 and inv.get_item_count()==1,i)
    inv.clear()
  end
  log('OE_REPAIR reused=7 over-limit=disconnected marked=disconnected unpaid=0')
end
return function(step,warm)
  if step==1 then
    local s=game.create_surface('oe-waterworks')
    s.generate_with_lab_tiles=true
    s.request_to_generate_chunks({0,0},3);s.force_generate_chunk_requests()
    storage.s=s
    game.forces.player.technologies['oe-elevation-3'].research_recursive()
  elseif not warm then
    local p=game.get_player(1)
    p.set_controller{type=defines.controllers.god};assert(p.teleport({0,0},storage.s))
    local inv=p.get_main_inventory();inv.clear()
    cross(p,inv);blocked(p,inv);mixed(p,inv);edits(p,inv)
    return true
  end
  return step==20
end

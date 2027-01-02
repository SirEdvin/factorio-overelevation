-- The planner and repair path use the same material boundary. Work in
-- world coordinates so reversing the ray cannot reverse a midpoint tie.
local route = require('__overelevation__.route')
local thermal = require('__overelevation__.thermal')
local part_name = require('__overelevation__.parts').name
local carriers = require('__overelevation__.carriers')
local function offset(pos,d,n)
  local v = route.vectors[d]
  return {x=pos.x+n*v[1],y=pos.y+n*v[2]}
end

local function content(tip)
  local e = tip.native
  local f = e and carriers.content(e)
  return f and f.name or tip.source.filter
end

local function span(a,b,d,n)
  local left,right = content(a),content(b)
  if left and right and left~=right then return end
  local list,prev = {},a.source
  for i=1,n-1 do
    local near = i*2<n or i*2==n and (d==4 or d==8)
    local tip = near and a or b
    if not carriers.compatible(prev,tip.source,d) then return end
    list[i] = route.part(tip.source.item,a.level,a.level,offset(a.position,d,i),d,tip.quality,nil,a.heated and b.heated)
    prev = tip.source
  end
  if carriers.compatible(prev,b.source,d) then return list end
end

local function port(surface,source,level,pos,quality,face)
  if thermal.cold(surface) then
    surface=game.surfaces['oe-deck-'..surface.index..'-'..level] or surface
  end
  local native = surface.find_entity({name=source.carriers[level],quality=quality},pos)
  return {source=source,level=level,position=pos,quality=quality,face=face,native=native}
end

-- A ramp is discoverable only at the end facing the searcher. Do not
-- mistake the identical payment proxies on its other two tiles for ports.
local function endpoint(player,c,level,pos,d,row,foot)
  local e,p = row.entity,row.part
  local source = c.sources[p.source]
  if not source or source.kind~='pipe' then return end
  if p.a==p.b then
    if not p.anchor or not foot then return end
  else
    local face = level==p.a and (e.direction+8)%16 or e.direction
    if face~=(d+8)%16 then return end
    local found = false
    for _,r in ipairs(route.local_parts(player.surface,offset(pos,d,1),c)) do
      if r.part.structure=='oe-ramp' and r.part.a==p.a and r.part.b==p.b and r.entity.direction==e.direction
          and r.entity.force==player.force and not r.entity.to_be_deconstructed() then found=true end
    end
    if not found then return end
  end
  local tip = port(player.surface,source,level,pos,e.quality.name)
  tip.entity,tip.heated = e,p.heated
  return tip
end

local function key(level,pos) return level..':'..pos.x..':'..pos.y end

-- Aligned, partly fulfilled requests are reusable. All other occupancy
-- terminates a ray, including an incompatible or marked nearer support.
local function ray(player,c,a,d,reserved,editing,stamp)
  local before = {}
  for n=1,c.span do
    local pos = offset(a.position,d,n)
    if reserved[key(a.level,pos)] then return end
    local row,foot
    for _,r in ipairs(route.local_parts(player.surface,pos,c)) do
      if route.occupies(c,r.part,a.level) then
        local e = r.entity
        if e.force~=player.force or e.to_be_deconstructed() then return end
        if r.part.structure=='oe-support' then foot=e
        elseif not r.part.source or row then return
        else row=r end
      end
    end
    if row and (row.part.anchor or row.part.a~=row.part.b) then
      local b = endpoint(player,c,a.level,pos,d,row,foot)
      if not b then return end
      local list = span(a,b,d,n)
      if not list then return end
      for i,spec in ipairs(list) do
        local old = before[i]
        if editing then
          if not old or old.entity.type=='entity-ghost' then return end
        elseif old and not (stamp and stamp[old.entity.unit_number]) then
          if old.name~=spec.name or old.entity.quality.name~=spec.quality then return end
        elseif not old and not route.can_place(player,spec) then return end
      end
      return list,b,before
    end
    if foot or row and (c.sources[row.part.source].kind~='pipe' or row.entity.direction%8~=d%8) then return end
    before[n]=row
  end
end

local function extend(player,c,t,bill,cells,axis)
  local source = c.sources[t.source]
  local reserved,tips = {},{}
  local function add(level,cell,face)
    if level==0 then return end
    local tip=port(player.surface,source,level,cell.position,t.quality,face)
    tip.preview=cell.deck or cell
    tip.heated=c.parts[tip.preview.name].heated
    tips[#tips+1]=tip
  end
  if t.level==t.target then
    for i,cell in ipairs(cells) do
      reserved[key(t.level,cell.position)]=true
      if cell.anchor and not cell.ramp then
        local spec=cell.deck or cell
        spec.arms={}
        if axis then
          spec.arms[axis],spec.arms[axis+8]=true,true
        else
          if i>1 then spec.arms[(cells[i-1].direction+8)%16]=true end
          if i<#cells then spec.arms[cell.direction]=true end
        end
        add(t.level,cell)
      end
    end
  else
    add(t.level,cells[2],(t.direction+8)%16)
    add(t.target,cells[4],t.direction)
  end
  local fluid = source.filter
  for _,tip in ipairs(tips) do
    local current = content(tip)
    if current and fluid and current~=fluid then return bill,{'oe.blocked'},cells end
    fluid = fluid or current
  end
  for _,tip in ipairs(tips) do
    for d=0,12,4 do
      if (not tip.face or tip.face==d) and d%8~=axis then
        local list,b,old = ray(player,c,tip,d,reserved)
        if list then
          local other = content(b)
          if not other or not fluid or other==fluid then
            tip.preview.arms=tip.preview.arms or {}
            tip.preview.arms[d]=true
            fluid = fluid or other
            bill.contacts = bill.contacts or {}
            bill.contacts[#bill.contacts+1] = b.entity
            for i,spec in ipairs(list) do
              route.due(bill,spec,old[i] and old[i].entity)
              reserved[key(tip.level,spec.position)]=true
              cells[#cells+1] = spec
            end
            cells[#cells+1] = {position=b.position,anchor=true}
          end
        end
      end
    end
  end
  return bill,nil,cells
end

-- Compare by material AND quality. Keep unchanged positions in place;
-- only replace a payment when the role or its material changes.
local function reconcile(c,bill,old,wanted)
  local edit = {old={},reuse={},surplus={}}
  local missing = {}
  for i,spec in ipairs(wanted) do
    local e = old[i]
    if e.name~=spec.name or e.quality.name~=spec.quality then
      edit.old[#edit.old+1]=e
      edit.surplus[#edit.surplus+1]=e
      missing[#missing+1]=spec
    end
  end
  for _,spec in ipairs(missing) do
    for i,e in ipairs(edit.surplus) do
      if c.parts[e.name].item==spec.item and e.quality.name==spec.quality then
        spec.credit=table.remove(edit.surplus,i)
        break
      end
    end
    local list = spec.credit and edit.reuse or bill
    list[#list+1]=spec
  end
  bill.edit=edit
end

local function retire(c,edit,inventory)
  for _,e in ipairs(edit.surplus) do
    local stack={name=c.parts[e.name].item,count=1,quality=e.quality}
    if not inventory or inventory.insert(stack)~=1 then
      e.surface.spill_item_stack{position=e.position,stack=stack,force=e.force,allow_belts=false}
    end
  end
  for _,e in ipairs(edit.old) do e.destroy{raise_destroy=true} end
end

-- A single click can promote a paid span tile to a junction. Never allow
-- a drag across an interior or reprice an unfinished or wet network.
local function split(player,c,t)
  if t.start and (t.start.x~=t.x or t.start.y~=t.y) then return end
  local pos,level = {x=t.x,y=t.y},t.level
  local tile
  for _,r in ipairs(route.local_parts(player.surface,pos,c)) do
    if route.occupies(c,r.part,level) then
      local p,e = r.part,r.entity
      if tile or not p.source or p.a~=p.b or p.anchor or c.sources[p.source].kind~='pipe'
          or e.type=='entity-ghost' or e.force~=player.force or e.to_be_deconstructed() then return end
      tile=e
    end
  end
  if not tile then return end
  local axis = tile.direction%8
  local oldtip=port(player.surface,c.sources[c.parts[tile.name].source],level,pos,tile.quality.name)
  if not oldtip.native then return end
  if carriers.fluid(oldtip.native) then return {},{'oe.loaded'} end
  local foot=route.part('oe-support',level,level,pos,axis,nil,nil,t.heated)
  if not route.can_place(player,foot) then return end
  local source=c.sources[t.source]
  local node=route.part(source.item,level,level,pos,axis,t.quality)
  node.name=part_name(source.item,level,level,true,nil,nil,t.heated)
  local a=port(player.surface,source,level,pos,t.quality)
  a.heated=t.heated
  local bill,old,wanted,cells={foot,contacts={}},{tile},{node},{{position=pos,anchor=true,deck=node}}
  for _,d in ipairs{axis,axis+8} do
    local list,b,rows=ray(player,c,a,d,{},true)
    if not list or not b.native then return end
    if oldtip.native.has_fluid_segment(1) and b.native.has_fluid_segment(1) then
      if b.native.get_fluid_segment_id(1)~=oldtip.native.get_fluid_segment_id(1) then return end
    else return {},{'oe.frozen'} end
    bill.contacts[#bill.contacts+1]=b.entity
    for i,spec in ipairs(list) do
      old[#old+1]=rows[i].entity
      wanted[#wanted+1]=spec
      cells[#cells+1]=spec
    end
  end
  reconcile(c,bill,old,wanted)
  return extend(player,c,t,bill,cells,axis)
end

-- Re-evaluate only ghosts introduced by the stamp. A reflection can move
-- the odd tile to the other material's half; paid parts are never repriced.
local function stamp(e,c,members)
  local p=c.parts[e.ghost_name]
  if not p then return end
  local ctx={surface=e.surface,force=e.force}
  for d=0,12,4 do
    local level=p.a==p.b and p.a or (d==e.direction and p.b or p.a)
    if level>0 and (p.anchor or e.direction%8==d%8) then
      local foot
      for _,row in ipairs(route.local_parts(e.surface,e.position,c)) do
        if row.part.structure=='oe-support' and row.part.a==level and row.part.b==level and row.entity.force==e.force
            and not row.entity.to_be_deconstructed() then foot=row.entity end
      end
      local a=endpoint(ctx,c,level,e.position,(d+8)%16,{entity=e,part=p},foot)
      if a then
        local list,_,before=ray(ctx,c,a,d,{},false,members)
        for i,spec in ipairs(list or {}) do
          local old=before[i] and before[i].entity
          if not old or members[old.unit_number] and (old.ghost_name~=spec.name or old.quality.name~=spec.quality) then
            if old then old.destroy() end
            e.surface.create_entity{name='entity-ghost',inner_name=spec.name,position=spec.position,
              force=e.force,direction=d,quality=spec.quality}
          end
        end
      end
    end
  end
end

return {extend=extend,span=span,split=split,reconcile=reconcile,retire=retire,stamp=stamp}

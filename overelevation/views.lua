-- Hardware that depends on a complete connection belongs to that connection,
-- not to a replaceable payment proxy. Clearing a span removes just its sockets.
local art = require('__overelevation__.hardware')
local vectors = require('__overelevation__.route').vectors
local treads = require('__overelevation__.treads')
local pipes = require('__overelevation__.pipe-views')
local function draw(group,s,pos,level,role,d,layer)
  group.views = group.views or {}
  group.views[#group.views+1] = rendering.draw_sprite{sprite=art.name(role,d),surface=s,
    target={pos.x,pos.y-level*art.rise},render_layer=layer}
end

local function incline(group,ramp,p,source)
  local pos,d = ramp.position,ramp.direction
  local layer = art.layers[math.max(p.a,p.b)]
  if source.face then
    treads.track(group.views,ramp.surface,pos,d,source,p.a,p.b)
  else
    local role = art.slope(source.kind=='pipe' and 'pipe' or 'belt',p.a,p.b)
    draw(group,ramp.surface,pos,(p.a+p.b)/2,role,d,layer)
  end
  if source.kind=='pipe' then return end
  local v = vectors[d]
  group.grade = {x=pos.x,y=pos.y,dx=v[1],dy=v[2],middle=(p.a+p.b)/2,
    rate=(p.b-p.a)/3,level=math.max(p.a,p.b)}
  storage.grades = storage.grades or {}
  group.grade_ids = {}
  for _,e in ipairs(group.native) do
    if e~=group.splitter and e.surface~=ramp.surface then
      storage.grades[e.unit_number] = group.grade
      group.grade_ids[e.unit_number] = true
    end
  end
end

local function bend(tip)
  if tip.source.kind=='pipe' then pipes.bend(tip) else treads.bend(tip) end
end

local function discard(group)
  for _,o in ipairs(group.views or {}) do if o.valid then o.destroy() end end
  for id in pairs(group.grade_ids or {}) do storage.grades[id]=nil end
  group.views,group.grade_ids=nil,nil
end

-- Publish only when paid, using positions rather than disposable proxies.
-- A branch's belt material is independent of its splitter and common deck.
local function transport(group)
  local c=prototypes.mod_data['oe-catalogue'].data
  group.views={}
  for i,e in ipairs(group.parts) do
    local p=c.parts[e.name]
    local source=c.sources[p.source]
    if p.structure=='oe-ramp' then
      local material=c.sources[c.parts[group.parts[i+1].name].source]
      if material.pictures then
        pipes.incline(group.views,e.surface,material.pictures,p.a,p.b,e,group.parts,i,group.ports)
      else incline(group,e,p,material) end
    elseif source and source.pictures and p.a==p.b then
      pipes.flat(group.views,e.surface,source.pictures,p.a,e,group.ports[e.unit_number])
    elseif source and source.face and (p.a==p.b or source.kind=='splitter') then
      local obj=treads.track(group.views,e.surface,e.position,e.direction,source,p.a,p.b)
      local tip=group.ports[e.unit_number]
      if tip then tip.tread=obj; treads.bend(tip) end
    end
  end
  for _,edge in ipairs(group.ends or {}) do
    local tip=edge.tip
    if tip.source.kind=='pipe' and not tip.source.pictures and not tip.face then
      draw(group,tip.entity.surface,tip.position,tip.level,'socket',edge.face,art.layers[tip.level])
    else bend(tip) end
  end
end

local function refresh(group)
  discard(group)
  local c=prototypes.mod_data['oe-catalogue'].data
  for _,tip in pairs(group.ports) do
    tip.tread,tip.pipe_view=nil,nil
    tip.source=c.sources[tip.source.name]
  end
  transport(group)
end

local function replace(group,id,e)
  if group.grade_ids and group.grade_ids[id] then
    group.grade_ids[id],group.grade_ids[e.unit_number] = nil,true
    storage.grades[id],storage.grades[e.unit_number] = nil,group.grade
  end
end

local function preview(player,t,parts,c,cells)
  local function add(role,p,level)
    t.drawings[#t.drawings+1] = rendering.draw_sprite{sprite=art.name(t.heated and (role:find('tower') or role:find('frame')) and 'heated-'..role or role,p.direction),surface=player.surface,
      players={player},target={p.position.x,p.position.y-level*art.rise},render_layer='air-object',
      tint={.46,.82,.74,.82}}
  end
  -- The bill omits paid parts. Preview an incomplete incline as one piece,
  -- even when only its frame or one of its three belts is missing.
  local material=c.sources[t.source]
  local corner,from
  if material.kind=='pipe' and t.level~=t.target and #parts>0 then
    -- Include an already paid frame when only the pipe tiles are due.
    local frame=cells[1]
    add(art.slope('frame',t.level,t.target),frame,(t.level+t.target)/2)
    if material.pictures then
      pipes.incline(t.drawings,player.surface,material.pictures,t.level,t.target,frame,cells,1,nil,player)
    else add(art.slope('pipe',t.level,t.target),frame,(t.level+t.target)/2) end
  elseif material.kind~='pipe' and t.level~=t.target and #parts>0 then
    parts=cells
    if material.kind=='splitter' then material=c.sources[c.parts[cells[4].name].source] end
  elseif material.kind=='transport-belt' and t.level==t.target then
    -- A drag has at most one turn. Its incoming tile may be a paid anchor.
    for i=2,#cells do
      if cells[i].direction~=cells[i-1].direction then
        corner,from=cells[i].deck,cells[i-1].direction
        break
      end
    end
  end
  for _,p in ipairs(parts) do
    local spec = c.parts[p.name]
    local a,b = spec.a,spec.b
    local source = c.sources[spec.source]
    if spec.structure=='oe-support' then add('tower-'..a,p,a==3 and .5/art.rise or 0)
    elseif spec.structure=='oe-ramp' and material.kind=='pipe' then
      -- Drawn with the complete geometry above, not the partial bill.
    elseif spec.structure=='oe-ramp' then
      add(art.slope('frame',a,b),p,(a+b)/2)
      if material.face then treads.track(t.drawings,player.surface,p.position,p.direction,material,a,b,nil,player)
      else add(art.slope(material.kind=='pipe' and 'pipe' or 'belt',a,b),p,(a+b)/2) end
    elseif source.pictures and a==b then
      pipes.flat(t.drawings,player.surface,source.pictures,a,p,nil,player)
    elseif source.face and (a==b or source.kind=='splitter') then
      treads.track(t.drawings,player.surface,p.position,p.direction,source,a,b,p==corner and from,player)
    elseif source.kind=='splitter' then add('splitter',p,a)
    elseif a==b then add(source.kind=='pipe' and (spec.anchor and 'hub' or 'pipe') or 'belt',p,a) end
  end
end

-- The native selection brackets sit on the shared floor tile. Outline the
-- selected deck at its projected height as well, only for this observer.
local function highlight(event)
  local index=event.player_index
  local previous=storage.highlights and storage.highlights[index]
  if previous then
    if previous.valid then previous.destroy() end
    storage.highlights[index]=nil
  end
  local player=game.get_player(index)
  local e=player and player.selected
  if not e then return end
  local part=prototypes.mod_data['oe-catalogue'].data.parts[e.name]
  if not part or part.a~=part.b or e.type=='container' then return end
  local y=-part.a*art.rise
  local foot=part.structure=='oe-support'
  storage.highlights=storage.highlights or {}
  storage.highlights[index]=rendering.draw_rectangle{surface=e.surface,players={player},
    color=foot and {1,.7,.1} or {.15,1,.85},width=3,
    left_top={entity=e,offset={-.51,y-.24}},right_bottom={entity=e,offset={.51,y+.24}}}
end

return {transport=transport,bend=bend,refresh=refresh,replace=replace,discard=discard,preview=preview,highlight=highlight}

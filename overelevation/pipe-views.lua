local art=require('__overelevation__.hardware')
local vectors=require('__overelevation__.route').vectors
local bit={[0]=1,[4]=2,[8]=4,[12]=8}

-- Only completed spans contribute arms. An incline end also has an inward
-- connection to the middle tile, even when its outer port is closed.
local function shape(pictures,arms,inward)
  local index=1+(bit[inward] or 0)
  for d in pairs(arms) do if d~=inward then index=index+bit[d] end end
  return pictures[index]
end

local function bend(tip)
  if not tip.pipe_view or not tip.pipe_view.valid then return end
  local inward=tip.face and (tip.face+8)%16
  tip.pipe_view.sprite=shape(tip.source.pictures,tip.edges,inward)
end

local function draw(list,surface,pictures,level,spec,arms,inward,player)
  spec.sprite=shape(pictures,arms,inward)
  spec.surface=surface
  spec.render_layer=art.layers[level]
  if player then
    spec.render_layer,spec.players,spec.tint='air-object',{player},{.46,.82,.74,.82}
  end
  local obj=rendering.draw_sprite(spec)
  list[#list+1]=obj
  return obj
end

local function straight(d) return {[d]=true,[(d+8)%16]=true} end

local function flat(list,surface,pictures,level,e,tip,player)
  local pos=e.position
  local arms=tip and tip.edges or player and e.arms or straight(e.direction)
  local obj=draw(list,surface,pictures,level,{target={pos.x,pos.y-level*art.rise}},arms,nil,player)
  if tip then tip.pipe_view=obj end
end

local function incline(list,surface,pictures,a,b,ramp,parts,start,ports,player)
  local d=ramp.direction
  for i=-1,1 do
    local part=parts[start+2+i]
    local tip=ports and ports[part.unit_number]
    local spec=art.incline(ramp.position,vectors[d],a,b,i)
    local inward,arms
    if i==0 or i==-1 and a==0 or i==1 and b==0 then
      arms=straight(d)
    else
      inward=i==-1 and d or (d+8)%16
      arms=tip and tip.edges or part.arms or {}
    end
    local obj=draw(list,surface,pictures,math.max(a,b),spec,arms,inward,player)
    if tip then tip.pipe_view=obj end
  end
end

return {flat=flat,incline=incline,bend=bend}

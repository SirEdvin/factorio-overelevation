-- Reference the installed provider's textures. TransportBeltAnimationSet rows
-- are one-based; a rendering animation expects just one direction's frames.
local directions = {'north','east','south','west'}
local defaults = {east=1, west=2, north=3, south=4, east_to_north=5, north_to_east=6,
  west_to_north=7, north_to_west=8, south_to_east=9, east_to_south=10,
  south_to_west=11, west_to_south=12}

local function row(sheet,index)
  if sheet.layers then
    local layers = {}
    for i,layer in ipairs(sheet.layers) do
      layers[i] = row(layer,index)
      if not layers[i] then return end
    end
    return {layers=layers}
  end
  -- A provider may pack directions across stripes or several files. Never
  -- guess a rectangle outside its sheet; keep the structural fallback then.
  local count = sheet.frame_count or 1
  local columns = sheet.line_length or 0
  if columns == 0 then columns = count end
  if not sheet.filename or sheet.stripes or sheet.filenames or count % columns ~= 0
      or index < 1 or index > (sheet.direction_count or 1) then return end
  local height = sheet.height or (type(sheet.size)=='table' and sheet.size[2] or sheet.size)
  if not height then return end
  local anim = table.deepcopy(sheet)
  local pos = sheet.position or {0,0}
  anim.x = sheet.x or pos[1]
  anim.y = (sheet.y or pos[2]) + (index-1)*height*(count/columns)
  anim.position,anim.direction_count = nil,nil
  return anim
end

local function define(source)
  local p = data.raw[source.kind][source.name]
  local set = p.belt_animation_set
  if not set or not set.animation_set then return end
  local animations = {}
  local function add(key,anim)
    if not anim then return end
    anim.type,anim.name = 'animation','oe-face-'..key..'-'..source.name
    animations[#animations+1] = anim
    return anim.name
  end
  local face = {speed=p.speed*(p.animation_speed_coefficient or 1)}
  if set.alternate then
    local sheet = set.animation_set
    while sheet.layers do sheet = sheet.layers[1] end
    face.half_cycle = (sheet.frame_count or 1)/2
  end
  for i,dir in ipairs(directions) do
    local d = (i-1)*4
    local function strip(key)
      return add(key,row(set.animation_set,set[key..'_index'] or defaults[key]))
    end
    face['run'..d] = strip(dir)
    if not face['run'..d] then return end
    if source.kind=='splitter' then
      local body = p.structure and p.structure[dir]
      if not body then return end
      local patch = p.structure_patch and p.structure_patch[dir]
      face['body'..d] = add('body-'..dir,table.deepcopy(body))
      if patch then
        face['patch'..d] = add('patch-'..dir,table.deepcopy(patch))
      end
      face.drive = p.structure_animation_speed_coefficient or 1
    else
      for _,turn in ipairs{4,12} do
        local from = (d+turn)%16
        -- The atlas names the incoming *side*, not the previous heading.
        -- An eastbound belt turning north enters through the west edge.
        local side = (from+8)%16
        face[from..':'..d] = strip(directions[side/4+1]..'_to_'..dir)
      end
    end
  end
  data:extend(animations)
  source.face = face
end

return define

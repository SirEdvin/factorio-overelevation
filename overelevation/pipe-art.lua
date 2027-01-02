-- PipePictures uses the direction of the connected arm, not of its cap.
-- Index by the four real ports (north=1, east=2, south=4, west=8).
local shapes = {
  'straight_vertical_single', 'ending_up', 'ending_right', 'corner_up_right',
  'ending_down', 'straight_vertical', 'corner_down_right', 't_right',
  'ending_left', 'corner_up_left', 'straight_horizontal', 't_up',
  'corner_down_left', 't_left', 't_down', 'cross',
}

-- A standalone sprite can use the first variation in a sheet or array.
-- Keep the provider's layer offsets, scale, colours and asset references.
local function first(p)
  if not p then return end
  p = p.sheet or p[1] or p
  local s = table.deepcopy(p)
  if s.layers then
    for i,layer in ipairs(s.layers) do
      s.layers[i]=first(layer)
      if not s.layers[i] then return end
    end
  elseif not s.filename then return end
  s.variation_count,s.line_length,s.repeat_count,s.lines_per_file=nil,nil,nil,nil
  return s
end

return function(source)
  local pictures = data.raw.pipe[source.name].pictures
  if not pictures then return end
  local sprites,names={},{}
  for i,key in ipairs(shapes) do
    local s=first(pictures[key])
    if not s then return end
    s.type,s.name='sprite','oe-pipe-'..key..'-'..source.name
    sprites[i],names[i]=s,s.name
  end
  data:extend(sprites)
  source.pictures=names
end

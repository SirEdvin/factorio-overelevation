-- Snapshot source entities and items before creating any internal prototypes.
local builtin = {pipe = true}
for _, prefix in ipairs{'', 'fast-', 'express-', 'turbo-'} do
  if prefix ~= 'turbo-' or mods['space-age'] then
    builtin[prefix .. 'transport-belt'] = true
    builtin[prefix .. 'splitter'] = true
  end
end

local function flag(p, name)
  for _, value in pairs(p.flags or {}) do if value == name then return true end end
  return false
end

local function eligible(p)
  if p.hidden or p.name:sub(1,3) == 'oe-' or flag(p, 'not-blueprintable') then return false end
  return not p.oe_ignore and (builtin[p.name] or settings.startup['oe-auto-integrate-mods'].value)
end

local function placements()
  local index = {}
  for class in pairs(defines.prototypes.item) do
    for name, item in pairs(data.raw[class] or {}) do
      local target = item.place_result
      if target and not item.hidden and not flag(item, 'only-in-cursor') then
        local list = index[target] or {}
        list[#list+1] = name
        index[target] = list
      end
    end
  end
  return index
end

local function source(p, items)
  if not items then return nil, 'no placing item' end
  if #items ~= 1 then return nil, 'ambiguous placing items' end
  local cost = p.placeable_by
  if cost then
    if cost[1] and not cost[2] then cost = cost[1] end
    if cost.item ~= items[1] or cost.count ~= 1 then return nil, 'inconsistent placement cost' end
  end
  local width = p.type == 'splitter' and 2 or 1
  local box = p.collision_box
  if flag(p, 'placeable-off-grid') or not box or (p.tile_width and p.tile_width ~= width)
    or (p.tile_height and p.tile_height ~= 1) then return nil, 'unsupported footprint' end
  local a, b = box.left_top or box[1], box.right_bottom or box[2]
  local w, h = (b.x or b[1]) - (a.x or a[1]), (b.y or b[2]) - (a.y or a[2])
  if math.ceil(w) ~= width or math.ceil(h) ~= 1 then return nil, 'unsupported footprint' end
  local entry = {name = p.name, kind = p.type, item = items[1]}
  if p.type == 'pipe' then
    local ports = p.fluid_box.pipe_connections or {}
    if #ports ~= 4 then return nil, 'expected four pipe ports' end
    entry.ports = {}
    entry.filter = p.fluid_box.filter
    for _, port in ipairs(ports) do
      local pos, direction = port.position, port.direction
      if (port.connection_type or 'normal') ~= 'normal' or not pos or (pos.x or pos[1]) ~= 0
        or (pos.y or pos[2]) ~= 0 or not direction or direction % 4 ~= 0 or entry.ports[direction / 4 + 1] then
        return nil, 'unsupported pipe geometry'
      end
      local category = port.connection_category or 'default'
      entry.ports[direction / 4 + 1] = type(category) == 'string' and {category} or table.deepcopy(category)
    end
  end
  return entry
end

return function()
  local excluded, items, result = {}, placements(), {}
  for name in settings.startup['oe-excluded-prototypes'].value:gmatch('[^,]+') do
    excluded[name:match('^%s*(.-)%s*$')] = true
  end
  for _, kind in ipairs{'pipe', 'splitter', 'transport-belt'} do
    local names = {}
    for name, p in pairs(data.raw[kind]) do
      if not excluded[name] and eligible(p) then names[#names+1] = name end
    end
    table.sort(names)
    for _, name in ipairs(names) do
      local entry, reason = source(data.raw[kind][name], items[name])
      if entry then result[#result+1] = entry
      else log('[Overelevation] Skipping ' .. name .. ': ' .. reason) end
    end
  end
  return result
end

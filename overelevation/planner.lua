local build = require('construction')
local turn = require('turn')
local views = require('views')
local events = defines.events
local tool = 'oe-planner'
local panel = 'oe-preview'

local function clear(player, t)
  local frame = player.gui.left[panel]
  if frame then frame.destroy() end
  for _, obj in ipairs(t.drawings) do if obj.valid then obj.destroy() end end
  t.drawings = {}
  t.ready, t.preview = false, nil
end

local function finish(player, t, restore)
  storage.plans[player.index] = nil
  clear(player, t)
  player.game_view_settings.update_entity_selection = t.hover
  local cursor = player.cursor_stack
  if cursor and cursor.valid_for_read and cursor.name == tool then cursor.clear() end
  if restore and cursor and not cursor.valid_for_read then
    local inv = player.get_main_inventory()
    local stack = inv and inv.find_item_stack{name = t.item, quality = t.quality}
    if stack then cursor.swap_stack(stack) end
  end
end

local function preview(player, t)
  clear(player, t)
  local parts, reason, cells = build.plan(player, t)
  local frame = player.gui.left.add{type = 'frame', name = panel, direction = 'vertical'}
  local from,to = t.level,t.target
  if t.merge then from,to = to,from end
  frame.add{type = 'label', name = 'status', caption = reason or {'oe.confirm', from, to}}
  frame.add{type = 'label', caption = {'oe.deck'}}
  frame.add{type = 'label', caption = {'oe.incline'}}
  local c = prototypes.mod_data['oe-catalogue'].data
  local source = c.sources[t.source]
  if source and source.kind == 'splitter' and t.level ~= t.target then
    frame.add{type='switch', name='oe-mode', switch_state=t.merge and 'right' or 'left',
      left_label_caption={'oe.split'}, right_label_caption={'oe.merge'}}
    frame.add{type='label',caption={t.merge and 'oe.incoming' or 'oe.outgoing',t.target}}
    local choices = build.branches(c,source)
    if #choices > 1 then
      local labels,selected = {{'oe.pick'}},1
      for i,id in ipairs(choices) do
        local item = c.sources[id].item
        labels[i+1] = {'','[item=' .. item .. '] ',prototypes.item[item].localised_name}
        if t.branch == id then selected = i+1 end
      end
      frame.add{type='drop-down',name='oe-material',items=labels,selected_index=selected,tags={choices=choices}}
    end
  end
  if player.force.technologies['oe-heated-platforms'] then
    frame.add{type='switch', name='oe-hardware', switch_state=t.heated and 'right' or 'left',
      left_label_caption={'oe.ordinary'}, right_label_caption={'oe.heated'}}
    if t.heated then frame.add{type='label', caption={'oe.feed'}} end
  end
  local bill = {}
  if parts and not reason then views.preview(player,t,parts,c,cells) end
  for _, p in ipairs(parts or {}) do
    local by_quality = bill[p.item] or {}
    by_quality[p.quality] = (by_quality[p.quality] or 0) + 1
    bill[p.item] = by_quality
  end
  for _, p in ipairs(cells or parts or {}) do
    local pos = p.position
    local radius = p.anchor and .47 or .35
    t.drawings[#t.drawings+1] = rendering.draw_rectangle{surface = player.surface, players = {player},
      left_top = {pos.x-radius,pos.y-radius}, right_bottom = {pos.x+radius,pos.y+radius}, width = 3,
      color = (p.blocked or reason and not cells) and {1,.15,.05} or p.anchor and {1,.8,.2} or {.2,.95,.8}}
  end
  for name, by_quality in pairs(bill) do
    for quality, count in pairs(by_quality) do
      local icon = '[item=' .. name .. '] '
      if quality ~= 'normal' then icon = icon .. '[quality=' .. quality .. '] ' end
      frame.add{type = 'label', caption = {'', icon, count, ' × ', prototypes.item[name].localised_name}}
    end
  end
  t.ready = reason == nil
  if t.ready then t.preview = parts end
end

local function at(player, t, pos)
  local x, y = math.floor(pos.x)+.5, math.floor(pos.y)+.5
  local confirm = t.ready and x == t.x and y == t.y
  t.x, t.y = x, y
  if confirm then
    if build.commit(player, t, t.preview) then
      clear(player, t)
      if t.merge or t.target == 0 and prototypes.mod_data['oe-catalogue'].data.sources[t.source].kind == 'splitter' then
        t.target = t.level
      else t.level = t.target end
      t.start = nil
      return
    end
  end
  preview(player, t)
end

script.on_event('oe-plan', function(event)
  local player = game.get_player(event.player_index)
  storage.plans = storage.plans or {}
  local old = storage.plans[player.index]
  if old then return finish(player, old, true) end
  local cursor = player.cursor_stack
  local c = prototypes.mod_data['oe-catalogue'].data
  local source = cursor and cursor.valid_for_read and c.items[cursor.name]
  if not source or player.cursor_stack_temporary then return player.print{'oe.source'} end
  local t = {source = source, item = cursor.name, quality = cursor.quality.name,
    level = 1, target = 1, direction = defines.direction.east, side = 1,
    hover = player.game_view_settings.update_entity_selection, drawings = {}}
  if not player.clear_cursor() or not cursor.set_stack{name = tool, count = 1} then return end
  storage.plans[player.index] = t
  player.game_view_settings.update_entity_selection = false
  player.clear_selected_entity()
  at(player, t, event.cursor_position)
end)

for _, key in ipairs{'up','down','deck-up','deck-down','rotate','reverse-rotate','flip-horizontal','flip-vertical'} do
  script.on_event('oe-' .. key, function(event)
    local t = storage.plans and storage.plans[event.player_index]
    local player = game.get_player(event.player_index)
    local deck = key == 'deck-up' or key == 'deck-down'
    if not t then
      if not deck and key ~= 'up' and key ~= 'down' then turn.turn(player,key) end
      return
    end
    if deck or key == 'up' or key == 'down' then
      local delta = (key == 'up' or key == 'deck-up') and 1 or -1
      local target = (deck and t.level or t.target) + delta
      local c = prototypes.mod_data['oe-catalogue'].data
      local minimum = deck and c.sources[t.source].kind == 'splitter' and 1 or 0
      if target < minimum or target > c.levels then return player.print{'oe.disabled'} end
      if deck then t.level = target
      elseif math.abs(target-t.level) > 1 then return player.print{'oe.single-step'} end
      t.target, t.start = target, nil
    else turn.transform(t,key) end
    t.ready = false
    at(player, t, event.cursor_position)
  end)
end

script.on_event(events.on_player_selected_area, function(event)
  local t = storage.plans and storage.plans[event.player_index]
  if not t or event.item ~= tool then return end
  local a, b = event.position, event.cursor_position
  local x, y = math.floor(a.x)+.5, math.floor(a.y)+.5
  if t.level == t.target and prototypes.mod_data['oe-catalogue'].data.sources[t.source].kind ~= 'splitter'
      and (math.floor(b.x) ~= math.floor(a.x) or math.floor(b.y) ~= math.floor(a.y)) then
    t.start, t.ready = {x = x, y = y}, false
    at(game.get_player(event.player_index), t, b)
  else
    if x ~= t.x or y ~= t.y then t.start = nil end
    at(game.get_player(event.player_index), t, a)
  end
end)

script.on_event({events.on_player_cursor_stack_changed, events.on_player_changed_surface,
  events.on_player_changed_force, events.on_player_died, events.on_player_removed,
  events.on_player_left_game}, function(event)
  local t = storage.plans and storage.plans[event.player_index]
  if not t then return end
  local player = game.get_player(event.player_index)
  if not player then storage.plans[event.player_index] = nil; return end
  local cursor = player.cursor_stack
  local changed = event.name == events.on_player_cursor_stack_changed
  if changed and cursor and cursor.valid_for_read and cursor.name == tool then return end
  finish(player, t, changed)
end)

local function change(event)
  local t = storage.plans and storage.plans[event.player_index]
  if not t then return end
  local player,el = game.get_player(event.player_index),event.element
  local frame = player.gui.left[panel]
  if not frame or not el or not el.valid or el.parent ~= frame then return end
  if el.name == 'oe-mode' then t.merge = el.switch_state == 'right'
  elseif el.name == 'oe-hardware' then t.heated = el.switch_state == 'right'
  elseif el.name == 'oe-material' then t.branch = el.tags.choices[el.selected_index-1]
  else return end
  preview(player,t)
  return true
end

local function reset()
  for index,plan in pairs(storage.plans or {}) do
    local player=game.get_player(index)
    if player then finish(player,plan,false) end
  end
  storage.plans=nil
end

return {change=change,reset=reset}

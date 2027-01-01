-- The client closes a native window on another surface. Expose the private
-- splitter's own settings here; signals and cargo never pass through the GUI.
local events, actions = defines.events, defines.input_action
local red,green = defines.wire_connector_id.circuit_red,defines.wire_connector_id.circuit_green
local panel = 'oe-splitter'
local operators = {'=','≠','<','≤','>','≥'}
local function comparison(op)
  for i,symbol in ipairs(operators) do if symbol == op then return i end end
  return 1
end

local function close(index)
  local views = storage.splitter_views
  local view = views and views[index]
  if not view then return end
  views[index] = nil
  if view.frame.valid then view.frame.destroy() end
end

local function allowed(player,group,action)
  local e = group.body
  return e.valid and group.splitter.valid and e.force == player.force and e.surface == player.surface
    and not e.to_be_deconstructed() and player.can_reach_entity(e)
    and (not player.permission_group or player.permission_group.allows_action(action))
end

local function wired(body)
  for _,id in ipairs{red,green} do
    local wire = body.get_wire_connector(id,false)
    if wire then
      for _,link in pairs(wire.connections) do if link.origin == defines.wire_origin.player then return true end end
    end
  end
end

local function condition(box,control,kind,side)
  local field = kind .. '_' .. side .. '_condition'
  local value = control[field]
  local row = box.add{type='flow',name=field,direction='horizontal'}
  row.style.vertical_align = 'center'
  row.add{type='label',caption={'oe.' .. side}}.style.width = 52
  row.add{type='choose-elem-button',name='first_signal',elem_type='signal',signal=value.first_signal}
  local op = row.add{type='drop-down',name='comparator',items=operators,selected_index=comparison(value.comparator)}
  op.style.width = 64
  row.add{type='choose-elem-button',name='second_signal',elem_type='signal',signal=value.second_signal}
  local n = row.add{type='textfield',name='constant',numeric=true,allow_negative=true,
    text=tostring(value.constant or 0),tooltip={'oe.constant'}}
  n.style.width,n.enabled = 128,not value.second_signal
end

local function draw(view)
  local body,native = view.group.body,view.group.splitter
  local control = native.get_or_create_control_behavior()
  local box = view.frame.settings
  box.clear()
  local circuit = wired(body)
  for _,kind in ipairs{'input','output'} do
    local row = box.add{type='flow',direction='horizontal'}
    row.style.vertical_align = 'center'
    row.add{type='label',caption={'oe.' .. kind}}.style.width = 132
    local field = 'splitter_' .. kind .. '_priority'
    local mode = 'set_' .. kind .. '_side'
    local switch = row.add{type='switch',name=field,allow_none_state=true,switch_state=native[field],
      left_label_caption={'oe.left'},right_label_caption={'oe.right'},tooltip={'oe.priority'}}
    switch.enabled = not control[mode]
    if circuit or control[mode] then
      row.add{type='checkbox',name=mode,state=control[mode],caption={'oe.circuit'}}
      if control[mode] then
        condition(box,control,kind,'left')
        condition(box,control,kind,'right')
      end
    end
    box.add{type='line'}
  end
  local row = box.add{type='flow',name='filter',direction='horizontal'}
  row.style.vertical_align = 'center'
  row.add{type='label',caption={'oe.filter'}}.style.width = 132
  local filter = native.splitter_filter or {}
  local item = row.add{type='choose-elem-button',name='item',elem_type='item',item=filter.name}
  item.enabled = not control.set_filter
  if script.feature_flags.quality then
    local op = row.add{type='drop-down',name='quality_op',items=operators,selected_index=comparison(filter.comparator)}
    op.style.width,op.enabled = 64,not control.set_filter
    row.add{type='choose-elem-button',name='filter_quality',elem_type='quality'}.elem_value = filter.quality
    row.filter_quality.enabled = not control.set_filter
  end
  if circuit or control.set_filter then
    row.add{type='checkbox',name='set_filter',state=control.set_filter,caption={'oe.circuit'}}
  end
  if circuit then
    local networks = control.input_networks
    local wires = box.add{type='flow',direction='horizontal'}
    for _,color in ipairs{'red','green'} do
      wires.add{type='checkbox',name=color,state=networks[color],caption={'oe.' .. color}}
    end
  end
  view.frame.force_auto_center()
end

script.on_event(events.on_gui_opened,function(event)
  local e = event.entity
  if not e or e.type ~= 'container' or not prototypes.mod_data['oe-catalogue'].data.parts[e.name] then return end
  local player = game.get_player(event.player_index)
  local group = storage.active and storage.active[e.unit_number]
  player.opened = nil
  close(player.index)
  if not group or group.body ~= e then return player.print{'oe.unfinished'} end
  if not allowed(player,group,actions.open_gui) then return end
  local frame = player.gui.screen.add{type='frame',name=panel,direction='vertical'}
  local title = frame.add{type='flow',direction='horizontal'}
  title.add{type='label',caption=e.localised_name,style='frame_title'}
  local grip = title.add{type='empty-widget',style='draggable_space_header'}
  grip.style.horizontally_stretchable,grip.style.height,grip.drag_target = true,24,frame
  title.add{type='sprite-button',name='close',sprite='utility/close',style='frame_action_button'}
  frame.add{type='frame',name='settings',direction='vertical',style='inside_shallow_frame'}
  frame.settings.style.padding = 12
  local view = {group=group,frame=frame}
  storage.splitter_views = storage.splitter_views or {}
  storage.splitter_views[player.index] = view
  draw(view)
  player.opened = frame
end)

script.on_event(events.on_gui_closed,function(event)
  local view = storage.splitter_views and storage.splitter_views[event.player_index]
  if view and view.frame == event.element then close(event.player_index) end
end)

local function change(event)
  local el = event.element
  local view = storage.splitter_views and storage.splitter_views[event.player_index]
  if not view or not el or not el.valid or not view.frame.valid then return end
  local root = el
  while root and root ~= view.frame do root = root.parent end
  if not root then return end
  local name = el.name
  if event.name == events.on_gui_click then
    if name == 'close' then close(event.player_index) end
    return
  end
  local player = game.get_player(event.player_index)
  local action = actions.set_circuit_condition
  if el.type == 'switch' then action = actions.set_splitter_priority
  elseif el.parent.name == 'filter' and el.type ~= 'checkbox' then action = actions.set_filter
  elseif name == 'red' or name == 'green' then action = actions.set_control_behavior_input_networks
  elseif el.type == 'checkbox' then action = actions.set_circuit_mode_of_operation end
  if not allowed(player,view.group,action) then return close(player.index) end
  local native = view.group.splitter
  local control = native.get_or_create_control_behavior()
  if el.type == 'switch' then
    native[name] = el.switch_state
  elseif name == 'red' or name == 'green' then
    local networks = control.input_networks
    networks[name] = el.state
    if networks.red or networks.green then control.input_networks = networks end
  elseif el.type == 'checkbox' then
    control[name] = el.state
  elseif el.parent.name == 'filter' then
    local row = el.parent
    local value = {name=row.item.elem_value}
    if row.filter_quality then
      value.quality = row.filter_quality.elem_value
      value.comparator = operators[row.quality_op.selected_index]
    end
    if value.name or value.quality then
      if native.splitter_output_priority == 'none' then native.splitter_output_priority = 'left' end
      native.splitter_filter = value
    else native.splitter_filter = nil end
  else
    local field = el.parent.name
    local value = control[field]
    if name == 'constant' then
      local n = tonumber(el.text)
      if not n or n < -2147483648 or n > 2147483647 or n%1 ~= 0 then return end
      value.constant = n
    elseif name == 'comparator' then value.comparator = operators[el.selected_index]
    else value[name] = el.elem_value end
    control[field] = value
  end
  for _,other in pairs(storage.splitter_views) do
    if other.group == view.group and other.frame.valid then draw(other) end
  end
end
script.on_event({events.on_gui_checked_state_changed,events.on_gui_elem_changed,
  events.on_gui_confirmed,events.on_gui_click},change)

local function close_group(group)
  for index,view in pairs(storage.splitter_views or {}) do if view.group == group then close(index) end end
end

return {close=close_group,change=change}

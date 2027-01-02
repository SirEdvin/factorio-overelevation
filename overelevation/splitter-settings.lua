-- Only copy public splitter settings. Never interpret blueprint keys as
-- object properties, entity IDs, payments, directions or unlocks.
local opposite = {left='right',right='left',none='none'}
local function snapshot(native,side)
  local control = native.get_or_create_control_behavior()
  local data = {side=side,networks=control.input_networks,set_filter=control.set_filter,
    filter=native.splitter_filter}
  for _,kind in ipairs{'input','output'} do
    local row = {priority=native['splitter_'..kind..'_priority'],circuit=control['set_'..kind..'_side']}
    for _,hand in ipairs{'left','right'} do
      local value = control[kind..'_'..hand..'_condition']
      value.fulfilled = nil
      row[hand] = value
    end
    data[kind] = row
  end
  return data
end

local function apply(native,data,flip)
  local control = native.get_or_create_control_behavior()
  for _,kind in ipairs{'input','output'} do
    local row = data[kind]
    native['splitter_'..kind..'_priority'] = flip and opposite[row.priority] or row.priority
    for _,hand in ipairs{'left','right'} do
      control[kind..'_'..hand..'_condition'] = row[flip and opposite[hand] or hand]
    end
    control['set_'..kind..'_side'] = row.circuit
  end
  if data.filter and not data.set_filter then native.splitter_filter = data.filter end
  control.input_networks = data.networks
  control.set_filter = data.set_filter
end

local function restore(group)
  local pending = storage.splitter_settings
  local id = group.body.unit_number
  if not pending or not pending[id] then return end
  local data = pending[id]
  pending[id] = nil
  -- A reflected ramp carries its own handedness witness, even if a script
  -- placed it without a player. Flat bodies use the player's paste parity.
  local flip = group.side~=nil and data.side~=group.side or not group.side and data.flip==true
  local initial = snapshot(group.splitter)
  if not pcall(apply,group.splitter,data,flip) then
    group.splitter.splitter_filter=nil
    apply(group.splitter,initial,false)
    log('[Overelevation] Ignored invalid splitter settings')
  end
end

return {snapshot=snapshot,apply=apply,restore=restore}

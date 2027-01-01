-- Can a native end stop be opened without losing a backed-up belt?
for _,row in ipairs{{'transport-belt','transport-belt'},{'linked-belt','linked-belt'},{'underground-belt','underground-belt'}} do
  local p=table.deepcopy(data.raw[row[1]][row[2]])
  p.name='oe-test-' .. row[2]
  p.fast_replaceable_group='oe-test-terminal'
  p.minable,p.next_upgrade,p.related_underground_belt=nil,nil,nil
  if row[1]=='linked-belt' then p.allow_side_loading=true end
  data:extend{p}
end

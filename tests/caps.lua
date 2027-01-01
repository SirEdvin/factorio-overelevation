local function count(e)
  local n=0
  for i=1,e.get_max_transport_line_index() do n=n+e.get_transport_line(i).get_item_count() end
  return n
end
return function(step)
  local s=game.surfaces[1]
  if step==1 then
    storage.rows={}
    for i,kind in ipairs{'linked-belt','underground-belt'} do
      local function put(name,x)
        return (assert(s.create_entity{name=name,position={x+.5,i*4+.5},direction=defines.direction.east,
          force='player',type='input'}))
      end
      storage.rows[i]={kind=kind,a=put('transport-belt',0),cap=put('oe-test-'..kind,1),b=put('transport-belt',2),sent=0}
    end
  end
  for _,r in ipairs(storage.rows) do
    if step<160 then
      for i=1,2 do if r.a.get_transport_line(i).insert_at_back('iron-plate') then r.sent=r.sent+1 end end
    end
    if step==220 then
      local before=count(r.cap)
      assert(before>0 and count(r.b)==0 and count(r.a)+before==r.sent)
      local e=s.create_entity{name='oe-test-transport-belt',position=r.cap.position,force='player',direction=defines.direction.east,fast_replace=true}
      log('OE_CAP '..r.kind..' cap='..before..' feed='..count(r.a)..' leaked='..count(r.b)..' sent='..r.sent..' old='..tostring(r.cap.valid)..' new='..tostring(e and count(e))..' spill='..s.count_entities_filtered{type='item-entity'})
      r.open=e
      assert(not r.cap.valid and count(e)==before and s.count_entities_filtered{type='item-entity'}==0)
    end
    if step==360 then
      local total=count(r.a)+count(r.b)+count(r.open)
      assert(count(r.b)>0 and total==r.sent)
      log('OE_OPEN '..r.kind..' sink='..count(r.b)..' total='..total)
    end
  end
  return step==180 or step==360
end

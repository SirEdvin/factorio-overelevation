-- The warm server is the unmodified previous player ZIP. Only the test
-- companion and the updated ZIP are present when loading its checkpoint.
return function(t,warm)
  if t==1 then
    local s=game.create_surface('oe-old-aquilo')
    storage.s=s
    s.generate_with_lab_tiles=true;s.request_to_generate_chunks({0,0},2);s.force_generate_chunk_requests()
    game.forces.player.technologies['oe-elevation-1'].research_recursive()
    for i=0,4 do
      for j,item in ipairs{'transport-belt','pipe'} do
        local pos={i+.5,j*3+.5}
        local anchor=i==0 or i==4
        local function put(name)
          return assert(s.create_entity{name=name,force='player',position=pos,direction=4,raise_built=true})
        end
        if anchor then put('oe-part-1-1-oe-support') end
        put((anchor and 'oe-node-' or 'oe-part-')..'1-1-'..item)
      end
    end
    storage.deck=game.surfaces['oe-deck-'..s.index..'-1']
    storage.tip=assert(storage.deck.find_entity('oe-stop-transport-belt',{4.5,3.5}))
    assert(storage.tip.get_transport_line(2).insert_at_back('iron-plate'))
    -- The previous release cannot join already frozen pipes. Assemble
    -- the live line before assigning this test map its cold climate.
    storage.pipes={}
    for i=0,4 do
      local e=assert(s.find_entity('oe-fluid-1-pipe',{i+.5,6.5}))
      table.insert(storage.pipes,e)
    end
    assert(storage.pipes[1].insert_fluid{name='water',amount=350,temperature=42}==350)
    game.planets.aquilo.associate_surface(s)
  elseif not warm and t==1200 then
    assert(storage.tip.valid and storage.tip.frozen and storage.tip.get_transport_line(2).get_item_count()==1)
    local total=0
    for i,old in ipairs(storage.pipes) do
      assert(not old.valid)
      local e=assert(storage.deck.find_entity('oe-fluid-1-pipe',{i-.5,6.5}))
      local f=assert(e.get_fluid(1))
      assert(e.frozen and f.name=='water' and math.abs(f.temperature-42)<.001)
      total=total+f.amount
      if i<5 then assert(e.get_fluid_box_linked_connection(2)) end
    end
    assert(math.abs(total-350)<.001,total)
    log('OE_UPGRADE lane2=1 water='..total)
    game.delete_surface(storage.s)
  elseif t==1210 then
    assert(not storage.deck.valid)
    log('OE_CLEANUP cold deck deleted')
  end
  return t==100 or t==1210
end

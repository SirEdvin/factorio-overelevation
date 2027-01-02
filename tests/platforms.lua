-- Exercise the actual technology in powered labs, not a research flag.
local id='oe-heated-platforms'
local cryo='cryogenic-science-pack'
local function check(f,on)
  assert(f.technologies[id].researched==on)
  assert(f.recipes['oe-heated-support'].enabled==on and f.recipes['oe-heated-ramp'].enabled==on)
  assert(not f.technologies['oe-elevation-2'].researched)
end
return function(t,warm)
  local f=game.forces.player
  if not script.active_mods['space-age'] then
    assert(not f.technologies[id] and not f.recipes['oe-heated-support'] and not f.recipes['oe-heated-ramp'])
    return t==10 or t==20
  end
  if t==1 then
    check(f,false)
    f.technologies['oe-elevation-1'].research_recursive()
    f.technologies[cryo].research_recursive()
    assert(f.recipes[cryo].enabled)
    check(f,false)
    local s=game.create_surface('oe-test-gate')
    s.generate_with_lab_tiles=true;s.request_to_generate_chunks({0,0},2);s.force_generate_chunk_requests()
    storage.labs={}
    for i=1,10 do
      local lab=assert(s.create_entity{name='lab',force=f,position={i*4+.5,.5}})
      storage.labs[i]=lab
      for _,ing in ipairs(f.technologies[id].research_unit_ingredients) do
        if ing.name~=cryo then assert(lab.get_inventory(defines.inventory.lab_input).insert{name=ing.name,count=50}==50) end
      end
    end
    f.laboratory_speed_modifier=179;assert(f.add_research(id));game.speed=16
  elseif not warm then
    check(f,true);check(game.create_force('test-unresearched'),false)
    log('OE_PLATFORM cold reload: both recipes unlocked for researching force only');return true
  end
  if storage.done then return t==storage.done+100 end
  for _,lab in ipairs(storage.labs) do lab.energy=1000000 end
  if t==120 then
    check(f,false);assert(f.research_progress==0 and f.current_research.name==id)
    log('OE_PLATFORM no cryogenic packs: progress=0 recipes=locked')
    for _,lab in ipairs(storage.labs) do assert(lab.get_inventory(defines.inventory.lab_input).insert{name=cryo,count=50}==50) end
  end
  assert(t<3000,'research stalled')
  if f.technologies[id].researched then
    assert(t>120);check(f,true);game.speed=1
    log('OE_PLATFORM real labs finished units='..f.technologies[id].research_unit_count..' at '..t)
    storage.done=t
  end
end
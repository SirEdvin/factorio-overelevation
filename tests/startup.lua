return function(step, warm)
  if step == 1 then storage.start = game.tick end
  assert(game.tick == storage.start + step - 1)
  assert(warm == (step <= 12), 'Unexpected reload boundary')
  return step == 12 or step == 24
end

i = 0
while i < RANGE32.size
  CHECK.error(RANGE32[i], RangeError)
  i += 1
end

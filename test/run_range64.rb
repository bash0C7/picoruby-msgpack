i = 0
while i < RANGE64.size
  CHECK.error(RANGE64[i], RangeError)
  i += 1
end

CHECK.vectors(B_ROUNDTRIP, true, true)
i = 0
while i < B_PACK_ERRORS.size
  CHECK.pack_error(B_PACK_ERRORS[i], RangeError)
  i += 1
end

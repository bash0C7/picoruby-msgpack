require "msgpack"

INT32 = -2147483648..2147483647

def hex(bytes)
  bytes.unpack1("H*")
end

def lit(v)
  case v
  when Float
    if v.nan? then "NAN"
    elsif v.infinite? then v > 0 ? "INF" : "-INF"
    else v.inspect
    end
  when Array then "[" + v.map { |x| lit(x) }.join(", ") + "]"
  when Hash then "{" + v.map { |k, x| "#{lit(k)} => #{lit(x)}" }.join(", ") + "}"
  else v.inspect
  end
end

def wide?(v)
  case v
  when Integer then !INT32.cover?(v)
  when Array then v.any? { |x| wide?(x) }
  when Hash then v.any? { |k, x| wide?(k) || wide?(x) }
  else false
  end
end

ROUNDTRIP = [
  nil, true, false,
  0, 1, 127, 128, 255, 256, 65535, 65536, 2147483647,
  -1, -32, -33, -128, -129, -32768, -32769, -2147483648,
  2147483648, 4294967295, 4294967296, 9223372036854775807,
  -2147483649, -9223372036854775808,
  0.0, -0.0, 1.5, -1.5, 0.1, 3.141592653589793, 1.0e300, -1.0e-300,
  2.2250738585072014e-308, 5.0e-324, 2.225073858507201e-308, 1.7976931348623157e308,
  Float::INFINITY, -Float::INFINITY, Float::NAN,
  "", "a", "あいう", "x" * 31, "x" * 32, "x" * 255, "x" * 256,
  [], [1, [2, [3]]], (1..15).to_a, (1..16).to_a,
  {}, { "a" => 1, "b" => [true, nil] }, { 1 => 2.5 },
  (1..15).to_h { |i| [i, i] }, (1..16).to_h { |i| [i, i] },
  { "big" => 4294967296 }
]

PACK_ONLY = [
  :sym, [:a, { b: :c }]
]

UNPACK_ONLY = %w[
  ca3fc00000 ca80000000 ca7f800000 caff800000 ca00000001
  cc01 cd0001 ce00000001 cf0000000000000001
  d0ff d1ffff d2ffffffff d3ffffffffffffffff
  c400 c403616263 c50003616263 c600000003616263
  d903616263 da0003616263 db00000003616263
  dc000101 dd0000000101 de00010102 df000000010102
]

ERRORS = [
  ["c1", "MessagePack::MalformedFormatError"],
  ["", "MessagePack::MalformedFormatError"],
  ["a4616263", "MessagePack::MalformedFormatError"],
  ["cd00", "MessagePack::MalformedFormatError"],
  ["9201", "MessagePack::MalformedFormatError"],
  ["0101", "MessagePack::MalformedFormatError"],
  ["d40100", "MessagePack::UnknownExtTypeError"],
  ["c702016162", "MessagePack::UnknownExtTypeError"],
  ["c7020161", "MessagePack::MalformedFormatError"]
]

LARGE = [
  ["str", 65535, "x" * 65535],
  ["str", 65536, "x" * 65536],
  ["array", 65536, [0] * 65536],
  ["map", 65536, (0...65536).to_h { |i| [i, 0] }]
]

RANGE32 = %w[ce80000000 cf0000000100000000 d3ffffffff7fffffff d30000000080000000]

RANGE64 = %w[cf8000000000000000 cfffffffffffffffff]

BIG_PACK_ERRORS = [18446744073709551616, -9223372036854775809]

def oracle_error(h)
  MessagePack.unpack([h].pack("H*"))
  nil
rescue MessagePack::UnknownExtTypeError
  "MessagePack::UnknownExtTypeError"
rescue MessagePack::MalformedFormatError, EOFError
  "MessagePack::MalformedFormatError"
end

out = ARGV.fetch(0)
narrow = { roundtrip: [], pack: [], unpack: [] }
wide = { roundtrip: [], pack: [], unpack: [] }

ROUNDTRIP.each do |v|
  bytes = MessagePack.pack(v)
  (wide?(v) ? wide : narrow)[:roundtrip] << "[#{lit(v)}, #{hex(bytes).inspect}]"
end
PACK_ONLY.each do |v|
  narrow[:pack] << "[#{lit(v)}, #{hex(MessagePack.pack(v)).inspect}]"
end
(UNPACK_ONLY + RANGE32).each do |h|
  v = MessagePack.unpack([h].pack("H*"))
  (wide?(v) ? wide : narrow)[:unpack] << "[#{lit(v)}, #{h.inspect}]"
end
ERRORS.each do |h, klass|
  got = oracle_error(h)
  raise "oracle disagrees on #{h}: #{got.inspect}" unless got == klass
end
big = RANGE64.map do |h|
  v = MessagePack.unpack([h].pack("H*"))
  raise "oracle disagrees on #{h}" unless hex(MessagePack.pack(v)) == h
  "[#{lit(v)}, #{h.inspect}]"
end
BIG_PACK_ERRORS.each do |v|
  packed = begin
    MessagePack.pack(v)
  rescue RangeError
    nil
  end
  raise "oracle packs #{v}" if packed
end

def emit(path, prefix, lists)
  File.open(path, "w") do |f|
    %i[roundtrip pack unpack].each do |k|
      f.puts "#{prefix}_#{k.upcase} = ["
      lists[k].each { |line| f.puts "  #{line}," }
      f.puts "]"
    end
  end
end

emit(File.join(out, "vectors.rb"), "V", narrow)
emit(File.join(out, "vectors_int64.rb"), "W", wide)
File.open(File.join(out, "vectors_errors.rb"), "w") do |f|
  f.puts "ERRORS = ["
  ERRORS.each { |h, k| f.puts "  [#{h.inspect}, #{k}]," }
  f.puts "]"
  f.puts "RANGE32 = #{RANGE32.inspect}"
  f.puts "RANGE64 = #{RANGE64.inspect}"
  f.puts "LARGE = ["
  LARGE.each do |kind, n, value|
    bytes = MessagePack.pack(value)
    f.puts "  [#{kind.inspect}, #{n}, #{hex(bytes[0, 5]).inspect}, #{bytes.bytesize}],"
  end
  f.puts "]"
end
File.open(File.join(out, "vectors_bigint.rb"), "w") do |f|
  f.puts "B_ROUNDTRIP = ["
  big.each { |line| f.puts "  #{line}," }
  f.puts "]"
  f.puts "B_PACK_ERRORS = #{BIG_PACK_ERRORS.inspect}"
end

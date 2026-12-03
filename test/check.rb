inf = 1.0
i = 0
while i < 1024
  inf = inf * 2.0
  i += 1
end
INF = inf
NAN = inf - inf

class Check
  DIGITS = "0123456789abcdef"

  def initialize
    @n = 0
    @f = 0
  end

  def hex(s)
    o = ""
    i = 0
    while i < s.bytesize
      b = s.getbyte(i)
      o << DIGITS.byteslice(b >> 4, 1)
      o << DIGITS.byteslice(b & 15, 1)
      i += 1
    end
    o
  end

  def nib(c)
    c >= 97 ? c - 87 : c - 48
  end

  def bytes(h)
    o = ""
    i = 0
    while i < h.bytesize
      o << ((nib(h.getbyte(i)) << 4) | nib(h.getbyte(i + 1))).chr
      i += 2
    end
    o
  end

  def negative_zero?(f)
    f == 0.0 && 1.0 / f < 0.0
  end

  def same(a, b)
    if a.is_a?(Float) && b.is_a?(Float)
      if a != a
        return b != b
      end
      return a == b && negative_zero?(a) == negative_zero?(b)
    end
    if a.is_a?(Array) && b.is_a?(Array)
      return false unless a.size == b.size
      i = 0
      while i < a.size
        return false unless same(a[i], b[i])
        i += 1
      end
      return true
    end
    if a.is_a?(Hash) && b.is_a?(Hash)
      ka = a.keys
      kb = b.keys
      return false unless same(ka, kb)
      i = 0
      while i < ka.size
        return false unless same(a[ka[i]], b[kb[i]])
        i += 1
      end
      return true
    end
    if a.is_a?(Integer) && b.is_a?(Integer)
      return a.to_s == b.to_s
    end
    a.class == b.class && a == b
  end

  def ok(cond, label)
    @n += 1
    unless cond
      @f += 1
      puts "FAIL #{label}"
    end
  end

  def pack(v, h)
    begin
      got = hex(MessagePack.pack(v))
      ok(got == h, "pack #{h.byteslice(0, 40)} got #{got.byteslice(0, 40)}")
    rescue => e
      ok(false, "pack #{h.byteslice(0, 40)} raised #{e.class}: #{e.message}")
    end
  end

  def unpack(v, h)
    begin
      ok(same(MessagePack.unpack(bytes(h)), v), "unpack #{h.byteslice(0, 40)}")
    rescue => e
      ok(false, "unpack #{h.byteslice(0, 40)} raised #{e.class}: #{e.message}")
    end
  end

  def error(h, klass)
    begin
      MessagePack.unpack(bytes(h))
      ok(false, "unpack #{h} raised nothing")
    rescue => e
      ok(e.is_a?(klass), "unpack #{h} raised #{e.class}")
    end
  end

  def pack_error(v, klass)
    begin
      MessagePack.pack(v)
      ok(false, "pack #{v.class} raised nothing")
    rescue => e
      ok(e.is_a?(klass), "pack #{v.class} raised #{e.class}")
    end
  end

  def vectors(list, packing, unpacking)
    i = 0
    while i < list.size
      pack(list[i][0], list[i][1]) if packing
      unpack(list[i][0], list[i][1]) if unpacking
      i += 1
    end
  end

  def errors(list)
    i = 0
    while i < list.size
      error(list[i][0], list[i][1])
      i += 1
    end
  end

  def build(kind, n)
    if kind == "str"
      v = ""
      while v.bytesize < n
        v << "x"
      end
    elsif kind == "array"
      v = []
      while v.size < n
        v << 0
      end
    else
      v = {}
      i = 0
      while i < n
        v[i] = 0
        i += 1
      end
    end
    v
  end

  def large(list)
    i = 0
    while i < list.size
      kind, n, head, size = list[i]
      begin
        v = build(kind, n)
        bytes = MessagePack.pack(v)
        ok(hex(bytes.byteslice(0, 5)) == head && bytes.bytesize == size, "pack #{kind} #{n}")
        ok(same(MessagePack.unpack(bytes), v), "unpack #{kind} #{n}")
      rescue => e
        ok(false, "#{kind} #{n} raised #{e.class}: #{e.message}")
      end
      i += 1
    end
  end

  def report
    puts "#{@n} tests, #{@f} failures"
  end
end

CHECK = Check.new

module MessagePack
  class UnpackError < StandardError
  end
  class MalformedFormatError < UnpackError
  end
  class UnknownExtTypeError < UnpackError
  end

  def self.pack(obj)
    pk = Packer.new
    pk.write(obj)
    pk.to_s
  end

  def self.unpack(bytes)
    uk = Unpacker.new(bytes)
    obj = uk.read
    unless uk.finished?
      raise MalformedFormatError, "extra bytes after the deserialized object"
    end
    obj
  end

  class Packer
    def initialize
      @buf = ""
    end

    def to_s
      @buf
    end

    def byte(n)
      @buf << n.chr
    end

    def uint(n, width)
      i = width - 1
      while i >= 0
        byte((n >> (8 * i)) & 0xff)
        i -= 1
      end
    end

    def head(n, fix, max_fix, wide16, wide32)
      if n <= max_fix
        byte(fix | n)
      elsif n <= 0xffff
        byte(wide16)
        uint(n, 2)
      else
        byte(wide32)
        uint(n, 4)
      end
    end

    def int(v)
      n = MessagePack.order(v)
      if n >= 0
        if n <= 0x7f
          byte(v)
        elsif n <= 0xff
          byte(0xcc)
          uint(v, 1)
        elsif n <= 0xffff
          byte(0xcd)
          uint(v, 2)
        elsif MessagePack.order(v >> 16) <= 0xffff
          byte(0xce)
          uint(v, 4)
        else
          if (v >> 48) > 0xffff
            raise RangeError, "integer out of range"
          end
          byte(0xcf)
          uint(v, 8)
        end
      elsif n >= -32
        byte(v & 0xff)
      elsif n >= -128
        byte(0xd0)
        uint(v, 1)
      elsif n >= -32768
        byte(0xd1)
        uint(v, 2)
      elsif n >= -2147483648
        byte(0xd2)
        uint(v, 4)
      else
        if ((-1 - v) >> 48) > 0x7fff
          raise RangeError, "integer out of range"
        end
        byte(0xd3)
        uint(v, 8)
      end
    end

    def str(s)
      n = s.bytesize
      if n <= 31
        byte(0xa0 | n)
      elsif n <= 0xff
        byte(0xd9)
        uint(n, 1)
      elsif n <= 0xffff
        byte(0xda)
        uint(n, 2)
      else
        byte(0xdb)
        uint(n, 4)
      end
      @buf << s
    end

    def write(obj)
      if obj.nil?
        byte(0xc0)
      elsif obj == true
        byte(0xc3)
      elsif obj == false
        byte(0xc2)
      elsif obj.is_a?(Integer)
        int(obj)
      elsif obj.is_a?(Float)
        byte(0xcb)
        @buf << MessagePack.float64_bytes(obj)
      elsif obj.is_a?(String)
        str(obj)
      elsif obj.is_a?(Symbol)
        str(obj.to_s)
      elsif obj.is_a?(Array)
        head(obj.size, 0x90, 15, 0xdc, 0xdd)
        i = 0
        while i < obj.size
          write(obj[i])
          i += 1
        end
      elsif obj.is_a?(Hash)
        ks = obj.keys
        head(ks.size, 0x80, 15, 0xde, 0xdf)
        i = 0
        while i < ks.size
          write(ks[i])
          write(obj[ks[i]])
          i += 1
        end
      else
        raise TypeError, "can't pack #{obj.class}"
      end
    end
  end

  class Unpacker
    def initialize(bytes)
      @s = bytes
      @i = 0
    end

    def finished?
      @i == @s.bytesize
    end

    def take(n)
      if @i + n > @s.bytesize
        raise MalformedFormatError, "unexpected end of data"
      end
      s = @s.byteslice(@i, n)
      @i += n
      s
    end

    def u8
      take(1).getbyte(0)
    end

    def u16
      s = take(2)
      (s.getbyte(0) << 8) | s.getbyte(1)
    end

    def ints(words)
      a = []
      while words > 0
        a << u16
        words -= 1
      end
      a
    end

    def array(n)
      a = []
      while n > 0
        a << read
        n -= 1
      end
      a
    end

    def hash(n)
      h = {}
      while n > 0
        k = read
        h[k] = read
        n -= 1
      end
      h
    end

    def ext(n)
      take(1)
      take(n)
      raise UnknownExtTypeError, "unknown ext type"
    end

    def read
      b = u8
      if b <= 0x7f
        b
      elsif b <= 0x8f
        hash(b & 0x0f)
      elsif b <= 0x9f
        array(b & 0x0f)
      elsif b <= 0xbf
        take(b & 0x1f)
      elsif b >= 0xe0
        b - 0x100
      elsif b == 0xc0
        nil
      elsif b == 0xc2
        false
      elsif b == 0xc3
        true
      elsif b == 0xc4 || b == 0xd9
        take(u8)
      elsif b == 0xc5 || b == 0xda
        take(u16)
      elsif b == 0xc6 || b == 0xdb
        take(MessagePack.uint32(ints(2)))
      elsif b == 0xc7
        ext(u8)
      elsif b == 0xc8
        ext(u16)
      elsif b == 0xc9
        ext(MessagePack.uint32(ints(2)))
      elsif b == 0xca
        MessagePack.float32(ints(2))
      elsif b == 0xcb
        MessagePack.float64(ints(4))
      elsif b == 0xcc
        u8
      elsif b == 0xcd
        u16
      elsif b == 0xce
        MessagePack.uint32(ints(2))
      elsif b == 0xcf
        MessagePack.uint64(ints(4))
      elsif b == 0xd0
        v = u8
        v >= 0x80 ? v - 0x100 : v
      elsif b == 0xd1
        v = u16
        v >= 0x8000 ? v - 0x10000 : v
      elsif b == 0xd2
        w = ints(2)
        w[0] >= 0x8000 ? (w[0] - 0x10000) * 0x10000 + w[1] : w[0] * 0x10000 + w[1]
      elsif b == 0xd3
        MessagePack.int64(ints(4))
      elsif b >= 0xd4 && b <= 0xd8
        ext(1 << (b - 0xd4))
      elsif b == 0xdc
        array(u16)
      elsif b == 0xdd
        array(MessagePack.uint32(ints(2)))
      elsif b == 0xde
        hash(u16)
      elsif b == 0xdf
        hash(MessagePack.uint32(ints(2)))
      else
        raise MalformedFormatError, "invalid byte"
      end
    end
  end

  def self.words(w)
    v = 0
    i = 0
    while i < w.size
      v = v * 0x10000 + w[i]
      i += 1
    end
    v
  end
end

if RUBY_ENGINE == "mruby/c"
  module MessagePack
    TWO64 = 18446744073709551616.0
    INT64 = ([0x10000].first * 0x10000).to_f != 0.0

    def self.order(v)
      v.to_f
    end

    def self.uint32(w)
      if !INT64 && w[0] >= 0x8000
        raise RangeError, "integer out of range"
      end
      words(w)
    end

    def self.uint64(w)
      if INT64 ? w[0] >= 0x8000 : (w[0] != 0 || w[1] != 0 || w[2] >= 0x8000)
        raise RangeError, "integer out of range"
      end
      words(w)
    end

    def self.int64(w)
      if w[0] < 0x8000
        return uint64(w)
      end
      if !INT64 && (w[0] != 0xffff || w[1] != 0xffff || w[2] < 0x8000)
        raise RangeError, "integer out of range"
      end
      v = w[0] - 0x10000
      i = 1
      while i < 4
        v = v * 0x10000 + w[i]
        i += 1
      end
      v
    end

    def self.scale(x, k)
      while k >= 64
        x = x * TWO64
        k -= 64
      end
      while k > 0
        x = x * 2.0
        k -= 1
      end
      while k <= -64
        x = x / TWO64
        k += 64
      end
      while k < 0
        x = x / 2.0
        k += 1
      end
      x
    end

    def self.special(mant, sign)
      inf = scale(1.0, 1024)
      v = mant == 0 ? inf : inf - inf
      sign == 1 ? -v : v
    end

    def self.float32(w)
      sign = w[0] >> 15
      e = (w[0] >> 7) & 0xff
      mant = (w[0] & 0x7f) * 65536.0 + w[1]
      if e == 0xff
        return special(mant, sign)
      end
      v = e == 0 ? scale(mant, -149) : scale(mant + 8388608.0, e - 150)
      sign == 1 ? -v : v
    end

    def self.float64(w)
      sign = w[0] >> 15
      e = (w[0] >> 4) & 0x7ff
      mant = (((w[0] & 0x0f) * 65536.0 + w[1]) * 65536.0 + w[2]) * 65536.0 + w[3]
      if e == 0x7ff
        return special(mant, sign)
      end
      v = e == 0 ? scale(mant, -1074) : scale(mant + 4503599627370496.0, e - 1075)
      sign == 1 ? -v : v
    end

    def self.float64_bytes(f)
      w = [0x7ff8, 0, 0, 0]
      if f == f
        sign = 0
        if f < 0.0 || (f == 0.0 && 1.0 / f < 0.0)
          sign = 1
          f = -f
        end
        if f != 0.0 && f * 0.5 == f
          w = [sign * 0x8000 + 0x7ff0, 0, 0, 0]
        else
          w = float64_words(f, sign)
        end
      end
      s = ""
      i = 0
      while i < 4
        s << (w[i] >> 8).chr
        s << (w[i] & 0xff).chr
        i += 1
      end
      s
    end

    def self.float64_words(m, sign)
      if m == 0.0
        return [sign * 0x8000, 0, 0, 0]
      end
      e = 1023
      while m >= TWO64
        m = m / TWO64
        e += 64
      end
      while m >= 2.0
        m = m / 2.0
        e += 1
      end
      while e > 64 && m * TWO64 < 1.0
        m = m * TWO64
        e -= 64
      end
      while e > 1 && m < 1.0
        m = m * 2.0
        e -= 1
      end
      if m < 1.0
        e = 0
      else
        m = m - 1.0
      end
      x = m * 16.0
      d0 = x.to_i
      w = [sign * 0x8000 + e * 16 + d0]
      x = x - d0
      i = 0
      while i < 3
        x = x * 65536.0
        d = x.to_i
        w << d
        x = x - d
        i += 1
      end
      w
    end
  end
else
  module MessagePack
    def self.order(v)
      v
    end

    def self.uint32(w)
      words(w)
    end

    def self.uint64(w)
      words(w)
    end

    def self.int64(w)
      if w[0] < 0x8000
        return words(w)
      end
      v = w[0] - 0x10000
      i = 1
      while i < 4
        v = v * 0x10000 + w[i]
        i += 1
      end
      v
    end

    def self.float32(w)
      [w[0], w[1]].pack("nn").unpack("g")[0]
    end

    def self.float64(w)
      w.pack("nnnn").unpack("G")[0]
    end

    def self.float64_bytes(f)
      f == f ? [f].pack("G") : [0x7ff8, 0, 0, 0].pack("nnnn")
    end
  end
end

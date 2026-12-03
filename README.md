# picoruby-msgpack

MessagePack for PicoRuby, mruby and mruby/c, written in pure Ruby.

## Usage

```ruby
require 'msgpack'   # PicoRuby only

bytes = MessagePack.pack({ "temp" => 21.5, "ids" => [1, 2, 3] })
MessagePack.unpack(bytes)   # => {"temp" => 21.5, "ids" => [1, 2, 3]}
```

`MessagePack.pack` and `MessagePack.unpack` are the whole API. For UTF-8
Strings and the other types below, they produce and read the same bytes as the
CRuby `msgpack` gem. Every String is packed as str; the CRuby gem packs binary
(ASCII-8BIT) Strings as bin instead.

## Installation

PicoRuby (mruby and mruby/c VMs) and mruby, in the build configuration:

```ruby
conf.gem github: 'bash0C7/picoruby-msgpack', branch: 'main'
```

On the mruby VM the gem depends on `mruby-pack` and `mruby-string-ext`.

mruby/c, which has no gem system: compile `mrblib/msgpack.rb` together with
the application, library first.

```sh
mrbc -o app.mrb picoruby-msgpack/mrblib/msgpack.rb app.rb
```

## Types

| Ruby | packed as | unpacked from |
|---|---|---|
| `nil`, `true`, `false` | nil, bool | nil, bool |
| Integer | the narrowest int / uint | any int / uint |
| Float | float64 | float32, float64 |
| String | str | str, bin |
| Symbol | str | — |
| Array | array | array |
| Hash | map | map |

Unpacking returns map keys as they are on the wire, so Symbol keys come back
as Strings.

Errors:

- `MessagePack::MalformedFormatError` (a `MessagePack::UnpackError`): truncated
  data, an invalid byte, or bytes left after the object.
- `MessagePack::UnknownExtTypeError` (a `MessagePack::UnpackError`): an ext type.
- `RangeError`: unpacking an integer that the VM's Integer cannot hold, or
  packing an Integer outside both the int64 and the uint64 range.
- `TypeError`: packing any other class.

On the mruby VM an integer beyond the build's Integer width unpacks as a
Bignum when `mruby-bigint` is built in, and raises `RangeError` without it.

## Limits on mruby/c

- Unpacking an integer outside the build's Integer range raises `RangeError`:
  the int32 range by default, the int64 range with `MRBC_INT64`.
- mruby/c holds String lengths and Array and Hash sizes in 16 bits, so a
  String (including the String `pack` returns), Array or Hash beyond that
  cannot be packed or unpacked.

## Development

Requirements: git, a C compiler, make, and Ruby with Bundler.

```sh
bundle install
bundle exec rake test
```

`rake test` clones mruby, mruby/c and PicoRuby at the revisions pinned in the
`Rakefile` into `build/`, builds each once, and then runs:

| task | what it checks |
|---|---|
| `subset` | `mrblib/msgpack.rb` uses only syntax and methods mruby/c has, and no integer literal outside int32 |
| `gem`, `gem_picoruby`, `gem_picoruby32`, `gem_femtoruby` | the gem builds into mruby, PicoRuby and FemtoRuby and round-trips a value |
| `mruby` | the test vectors with 64-bit integers and `mruby-bigint`, including uint64 values above the int64 range |
| `picoruby` | the test vectors on PicoRuby's mruby VM with 64-bit integers and no `mruby-bigint` |
| `picoruby32` | the test vectors on PicoRuby's mruby VM with 32-bit integers, word boxing and `mruby-bigint`, including uint64 values above the int64 range |
| `mrubyc32`, `mrubyc64`, `femtoruby` | the test vectors on mruby/c with 32-bit or 64-bit integers |
| `<target>_large`, for each target above | the 16-bit and 32-bit length forms of str, array and map, with values built at run time |

Each task can be run on its own, for example `bundle exec rake mrubyc32`. The
expected values come from the CRuby `msgpack` gem. `rake test` runs every task
even when one fails, then lists the failed ones. Each step writes its full
output to `build/logs/<step>.log`.

## License

MIT

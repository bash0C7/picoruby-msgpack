# picoruby-msgpack

MessagePack for PicoRuby, mruby and mruby/c, written in pure Ruby.

## Usage

```ruby
require 'msgpack'   # PicoRuby only

bytes = MessagePack.pack({ "temp" => 21.5, "ids" => [1, 2, 3] })
MessagePack.unpack(bytes)   # => {"temp" => 21.5, "ids" => [1, 2, 3]}
```

`MessagePack.pack` and `MessagePack.unpack` produce and read the same bytes as
the CRuby `msgpack` gem.

## Installation

PicoRuby (both VMs) and mruby, in the build configuration:

```ruby
conf.gem github: 'bash0C7/picoruby-msgpack', branch: 'main'
```

On mruby the gem depends on `mruby-pack`.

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

Errors:

- `MessagePack::MalformedFormatError` (a `MessagePack::UnpackError`): truncated
  data, an invalid byte, or bytes left after the object.
- `MessagePack::UnknownExtTypeError` (a `MessagePack::UnpackError`): an ext type.
- `RangeError`: an integer that does not fit the VM's Integer, such as a uint64
  above the int64 range.
- `TypeError`: packing any other class.

## Limits on mruby/c

- With 32-bit integers (the mruby/c default), unpacking an integer outside the
  int32 range raises `RangeError`.
- Strings, including the String `pack` returns, must stay under 64 KiB, and
  Arrays and Hashes must have fewer than 65536 elements.

## Development

```sh
bundle install
bundle exec rake test
```

`rake test` clones mruby 4.1.0 and mruby/c release4.0.0 into `build/`, then
runs the test vectors on mruby and on mruby/c with 32-bit and 64-bit integers.
The expected bytes come from the CRuby `msgpack` gem. Each step writes its full
output to `build/logs/<step>.log`.

## License

MIT

require "msgpack"
p MessagePack.unpack(MessagePack.pack([1.5, "a", { "k" => -1 }]))

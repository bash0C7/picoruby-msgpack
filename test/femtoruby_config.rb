MRuby::Build.new do |conf|
  conf.toolchain
  conf.build_dir = File.join(MRUBY_ROOT, "build", "msgpack_femtoruby")

  conf.cc.defines << "PICORB_PLATFORM_POSIX"
  conf.cc.defines << "PICORB_INT64"
  conf.cc.defines << "MRBC_TICK_UNIT=4"
  conf.cc.defines << "MRBC_TIMESLICE_TICK_COUNT=3"
  conf.cc.defines << "MRBC_USE_STRING_UTF8"

  conf.femtoruby

  conf.gembox "minimum"
  conf.gem core: "picoruby-machine"
  conf.gem core: "picoruby-require"
  conf.gem File.expand_path("..", __dir__)
end

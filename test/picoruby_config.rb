MRuby::Build.new do |conf|
  conf.toolchain
  conf.build_dir = File.join(MRUBY_ROOT, "build", "msgpack_picoruby")

  conf.cc.defines << "MRB_TICK_UNIT=4"
  conf.cc.defines << "MRB_TIMESLICE_TICK_COUNT=3"
  conf.cc.defines << "PICORB_PLATFORM_POSIX"
  conf.cc.defines << "MRB_INT64"
  conf.cc.defines << "MRB_NO_BOXING"
  conf.cc.defines << "MRB_UTF8_STRING"

  conf.picoruby

  conf.gembox "minimum"
  conf.gem core: "picoruby-machine"
  conf.gem core: "picoruby-require"
  conf.gem File.expand_path("..", __dir__)
end

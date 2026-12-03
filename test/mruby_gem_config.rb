MRuby::Build.new do |conf|
  conf.toolchain
  conf.build_dir = File.join(MRUBY_ROOT, "build", "gem")
  conf.gem core: "mruby-bin-mruby"
  conf.gem File.expand_path("..", __dir__)
end

MRuby::Gem::Specification.new('picoruby-msgpack') do |spec|
  spec.license = 'MIT'
  spec.author  = 'bash0C7'
  spec.summary = 'MessagePack for PicoRuby, mruby and mruby/c in pure Ruby'

  %w[mruby-pack mruby-string-ext].each do |name|
    if !build.respond_to?(:picoruby?)
      spec.add_dependency name
    elsif build.picoruby?
      spec.add_dependency name, gemdir: "#{MRUBY_ROOT}/mrbgems/picoruby-mruby/lib/mruby/mrbgems/#{name}"
    end
  end
end

MRuby::Gem::Specification.new('picoruby-msgpack') do |spec|
  spec.license = 'MIT'
  spec.author  = 'bash0C7'
  spec.summary = 'MessagePack for PicoRuby, mruby and mruby/c in pure Ruby'

  spec.add_dependency 'mruby-pack' unless build.cc.defines.include?('PICORB_VM_MRUBYC')
end

require "rake/clean"
require "timeout"

ROOT = __dir__
BUILD = File.join(ROOT, "build")
LOGS = File.join(BUILD, "logs")
LIB = File.join(ROOT, "mrblib", "msgpack.rb")
GEMSPEC = File.join(ROOT, "mrbgem.rake")

MRUBY_DIR = File.join(BUILD, "mruby")
MRUBY = File.join(MRUBY_DIR, "build", "host", "bin", "mruby")
MRBC = File.join(MRUBY_DIR, "build", "host", "bin", "mrbc")
GEM_MRUBY = File.join(MRUBY_DIR, "build", "gem", "bin", "mruby")

MRUBYC_DIR = File.join(BUILD, "mrubyc")
MRUBYC_AUTOGEN = File.join(MRUBYC_DIR, "src", "_autogen_builtin_symbol.h")

PICORUBY_DIR = File.join(BUILD, "picoruby")
PICORUBY_COMMIT = "9650a7c53b0d6e0adfd4004a5c30fb28fa4f255d"
PICORUBY_SUBMODULES = %w[
  mrbgems/mruby-compiler mrbgems/mruby-bin-mrbc mrbgems/picoruby-mruby/lib/mruby
  mrbgems/picoruby-mrubyc/lib/mrubyc mrbgems/picoruby-machine/lib/estalloc
]

CLOBBER.include(BUILD)

def t(name)
  File.join(ROOT, "test", "#{name}.rb")
end

def v(name)
  File.join(BUILD, "#{name}.rb")
end

def part(name)
  return LIB if name == "lib"
  name.start_with?("vectors") ? v(name) : t(name)
end

VECTORS = %w[vectors vectors_int64 vectors_errors vectors_bigint].map { |n| v(n) }

def logged(name, *cmd, env: {}, chdir: ROOT)
  mkdir_p LOGS, verbose: false
  log = File.join(LOGS, "#{name}.log")
  ok = system(env, *cmd, chdir: chdir, out: log, err: [:child, :out])
  abort "#{name}: failed, see #{log}" unless ok
  log
end

FAILURES = []
at_exit { abort "failed: #{FAILURES.join(", ")}" unless FAILURES.empty? }

def run_tests(name, *cmd, env: {})
  mkdir_p LOGS, verbose: false
  log = File.join(LOGS, "#{name}.log")
  pid = spawn(env, *cmd, out: log, err: [:child, :out])
  status = begin
    Timeout.timeout(300) { Process.wait2(pid).last }
  rescue Timeout::Error
    Process.kill(:KILL, pid)
    Process.wait(pid)
    "timed out"
  end
  ok = status.respond_to?(:success?) && status.success?
  summary = File.readlines(log).grep(/ tests, /).last.to_s.strip
  puts "#{name}: #{summary.empty? ? "no summary" : summary}#{ok ? "" : ", #{status}"} (#{log})"
  FAILURES << name unless ok && summary.end_with?(" 0 failures")
end

def smoke(name, *cmd)
  log = logged(name, *cmd)
  out = File.read(log).strip
  puts "#{name}: #{out} (#{log})"
  abort "#{name}: unexpected output, see #{log}" unless out.delete(" ") == '[1.5,"a",{"k"=>-1}]'
end

directory BUILD

file MRUBY_DIR => BUILD do
  logged("clone_mruby", "git", "clone", "--depth", "1", "--branch", "4.1.0", "https://github.com/mruby/mruby.git", MRUBY_DIR)
end

file MRUBY => [MRUBY_DIR, t("mruby_config")] do
  logged("build_mruby", "rake", "all", env: { "MRUBY_CONFIG" => t("mruby_config") }, chdir: MRUBY_DIR)
end

file GEM_MRUBY => [MRUBY_DIR, GEMSPEC, LIB, t("mruby_gem_config")] do
  logged("build_mruby_gem", "rake", "all", env: { "MRUBY_CONFIG" => t("mruby_gem_config") }, chdir: MRUBY_DIR)
end

file MRUBYC_DIR => BUILD do
  logged("clone_mrubyc", "git", "clone", "--depth", "1", "--branch", "release4.0.0", "https://github.com/mrubyc/mrubyc.git", MRUBYC_DIR)
end

file MRUBYC_AUTOGEN => MRUBYC_DIR do
  logged("autogen_mrubyc", "make", "-C", File.join(MRUBYC_DIR, "src"), "autogen")
end

[32, 64].each do |bits|
  file File.join(BUILD, "mrubyc#{bits}") => MRUBYC_AUTOGEN do |task|
    srcs = Dir.glob(File.join(MRUBYC_DIR, "src", "*.c")) +
           [File.join(MRUBYC_DIR, "hal", "posix", "hal.c"), File.join(MRUBYC_DIR, "sample_c", "sample_scheduler.c")]
    defs = ["-DMRBC_ALLOC_LIBC"]
    defs << "-DMRBC_INT64" if bits == 64
    logged("build_mrubyc#{bits}", "cc", "-O1", *defs, "-I", File.join(MRUBYC_DIR, "src"),
           "-I", File.join(MRUBYC_DIR, "hal", "posix"), *srcs, "-o", task.name)
  end
end

file PICORUBY_DIR => BUILD do
  mkdir_p PICORUBY_DIR
  logged("clone_picoruby_init", "git", "init", "-q", chdir: PICORUBY_DIR)
  logged("clone_picoruby_fetch", "git", "fetch", "--depth", "1", "https://github.com/picoruby/picoruby.git", PICORUBY_COMMIT, chdir: PICORUBY_DIR)
  logged("clone_picoruby_checkout", "git", "checkout", "-q", "FETCH_HEAD", chdir: PICORUBY_DIR)
  logged("clone_picoruby_submodules", "git", "submodule", "update", "--init", "--recursive", "--depth", "1", *PICORUBY_SUBMODULES, chdir: PICORUBY_DIR)
end

PICORUBY_VMS = { "picoruby" => "picoruby", "picoruby32" => "picoruby", "femtoruby" => "femtoruby" }

def picoruby_exe(vm)
  File.join(PICORUBY_DIR, "build", "msgpack_#{vm}", "bin", PICORUBY_VMS.fetch(vm))
end

PICORUBY_VMS.each_key do |vm|
  file picoruby_exe(vm) => [PICORUBY_DIR, GEMSPEC, LIB, t("#{vm}_config")] do
    rm_rf File.join(PICORUBY_DIR, "build", "msgpack_#{vm}")
    logged("build_#{vm}", "rake", "all", env: { "MRUBY_CONFIG" => t("#{vm}_config") }, chdir: PICORUBY_DIR)
  end
end

file VECTORS.first => [BUILD, t("gen_vectors")] do
  logged("gen_vectors", RbConfig.ruby, t("gen_vectors"), BUILD)
end
VECTORS.drop(1).each { |f| file f => VECTORS.first }

task :subset => MRUBYC_DIR do
  logged("subset", RbConfig.ruby, t("check_subset"), LIB, MRUBYC_DIR)
  puts "subset: passed"
end

task :gem => GEM_MRUBY do
  smoke("gem_mruby", GEM_MRUBY, "-e", 'p MessagePack.unpack(MessagePack.pack([1.5, "a", { "k" => -1 }]))')
end

PICORUBY_VMS.each_key do |vm|
  task "gem_#{vm}" => picoruby_exe(vm) do
    smoke("gem_#{vm}", picoruby_exe(vm), t("smoke"))
  end
end

COMMON = %w[lib check vectors vectors_errors run]
INT64 = %w[vectors_int64 run_int64]

LARGE_PARTS = %w[lib check vectors_errors run_large report]

COMPILED = {
  "mruby" => [MRUBY, COMMON + INT64 + %w[vectors_bigint run_bigint report]],
  "mrubyc32" => [File.join(BUILD, "mrubyc32"), COMMON + %w[run_int32 run_range64 report]],
  "mrubyc64" => [File.join(BUILD, "mrubyc64"), COMMON + INT64 + %w[run_range64 report]]
}

SCRIPTED = {
  "picoruby" => [picoruby_exe("picoruby"), COMMON + INT64 + %w[run_range64 report]],
  "picoruby32" => [picoruby_exe("picoruby32"), COMMON + INT64 + %w[vectors_bigint run_bigint report]],
  "femtoruby" => [picoruby_exe("femtoruby"), COMMON + INT64 + %w[run_range64 report]]
}

COMPILED.each do |target, (exe, parts)|
  { target => parts, "#{target}_large" => LARGE_PARTS }.each do |name, files|
    task name => [MRUBY, exe, *VECTORS] do
      mrb = File.join(BUILD, "test_#{name}.mrb")
      logged("compile_#{name}", MRBC, "-o", mrb, *files.map { |p| part(p) })
      run_tests("test_#{name}", *(target == "mruby" ? [exe, "-b", mrb] : [exe, mrb]))
    end
  end
end

SCRIPTED.each do |target, (exe, parts)|
  { target => parts, "#{target}_large" => LARGE_PARTS }.each do |name, files|
    task name => [exe, *VECTORS] do
      script = File.join(BUILD, "test_#{name}.rb")
      File.write(script, files.map { |p| File.read(part(p)) }.join("\n"))
      run_tests("test_#{name}", exe, script, env: { "PICORUBY_HEAP_SIZE" => "262144" })
    end
  end
end

TARGETS = COMPILED.keys + SCRIPTED.keys

task :test => [:subset, :gem, *PICORUBY_VMS.keys.map { |vm| "gem_#{vm}" }, *TARGETS, *TARGETS.map { |name| "#{name}_large" }]
task :default => :test

require "rake/clean"

ROOT = __dir__
BUILD = File.join(ROOT, "build")
LOGS = File.join(BUILD, "logs")
LIB = File.join(ROOT, "mrblib", "msgpack.rb")
MRUBY_DIR = File.join(BUILD, "mruby")
MRUBYC_DIR = File.join(BUILD, "mrubyc")
MRUBY = File.join(MRUBY_DIR, "build", "host", "bin", "mruby")
MRBC = File.join(MRUBY_DIR, "build", "host", "bin", "mrbc")
MRUBYC_AUTOGEN = File.join(MRUBYC_DIR, "src", "_autogen_builtin_symbol.h")

CLOBBER.include(BUILD)

def t(name)
  File.join(ROOT, "test", "#{name}.rb")
end

def v(name)
  File.join(BUILD, "#{name}.rb")
end

VECTORS = %w[vectors vectors_int64 vectors_errors].map { |n| v(n) }

def logged(name, *cmd, env: {}, chdir: ROOT)
  mkdir_p LOGS, verbose: false
  log = File.join(LOGS, "#{name}.log")
  ok = system(env, *cmd, chdir: chdir, out: log, err: [:child, :out])
  abort "#{name}: failed, see #{log}" unless ok
  log
end

def run_tests(name, *cmd)
  log = logged(name, *cmd)
  summary = File.readlines(log).grep(/ tests, /).last.to_s.strip
  puts "#{name}: #{summary} (#{log})"
  abort "#{name}: failed, see #{log}" unless summary.end_with?(" 0 failures")
end

directory BUILD

file MRUBY_DIR => BUILD do
  logged("clone_mruby", "git", "clone", "--depth", "1", "--branch", "4.1.0", "https://github.com/mruby/mruby.git", MRUBY_DIR)
end

file MRUBYC_DIR => BUILD do
  logged("clone_mrubyc", "git", "clone", "--depth", "1", "--branch", "release4.0.0", "https://github.com/mrubyc/mrubyc.git", MRUBYC_DIR)
end

file MRUBY => [MRUBY_DIR, LIB, File.join(ROOT, "mrbgem.rake"), t("mruby_config")] do
  logged("build_mruby", "rake", "all", env: { "MRUBY_CONFIG" => t("mruby_config") }, chdir: MRUBY_DIR)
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

file VECTORS.first => [BUILD, t("gen_vectors")] do
  logged("gen_vectors", RbConfig.ruby, t("gen_vectors"), BUILD)
end
VECTORS.drop(1).each { |f| file f => VECTORS.first }

task :subset => MRUBYC_DIR do
  logged("subset", RbConfig.ruby, t("check_subset"), LIB, MRUBYC_DIR)
  puts "subset: passed"
end

TARGETS = {
  "mruby" => %w[check vectors vectors_int64 vectors_errors run run_int64 run_large report],
  "mrubyc32" => %w[lib check vectors vectors_errors run run_int32 report],
  "mrubyc64" => %w[lib check vectors vectors_int64 vectors_errors run run_int64 report]
}

TARGETS.each do |target, parts|
  exe = target == "mruby" ? MRUBY : File.join(BUILD, target)
  task target => [MRUBY, exe, *VECTORS] do
    mrb = File.join(BUILD, "test_#{target}.mrb")
    files = parts.map { |p| p == "lib" ? LIB : (p.start_with?("vectors") ? v(p) : t(p)) }
    logged("compile_#{target}", MRBC, "-o", mrb, *files)
    run_tests("test_#{target}", *(target == "mruby" ? [exe, "-b", mrb] : [exe, mrb]))
  end
end

task :test => [:subset, *TARGETS.keys]
task :default => :test

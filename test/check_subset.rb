require "prism"

lib, mrubyc_dir = ARGV
INT32 = -2147483648..2147483647
VM_OPS = %w[+ - * / == != < <= > >= ! -@]
FORBIDDEN = [
  Prism::DefinedNode, Prism::RescueModifierNode, Prism::LambdaNode,
  Prism::KeywordRestParameterNode, Prism::AssocSplatNode, Prism::BlockArgumentNode
]

def walk(node, &blk)
  return unless node
  yield node
  node.compact_child_nodes.each { |c| walk(c, &blk) }
end

def mrubyc_branch?(node)
  return false unless node.is_a?(Prism::IfNode)
  pred = node.predicate
  pred.is_a?(Prism::CallNode) && pred.name == :== &&
    pred.receiver.is_a?(Prism::ConstantReadNode) && pred.receiver.name == :RUBY_ENGINE &&
    pred.arguments&.arguments&.first.is_a?(Prism::StringNode) &&
    pred.arguments.arguments.first.unescaped == "mruby/c"
end

tree = Prism.parse_file(lib)
abort tree.errors.map(&:message).join("\n") unless tree.success?

problems = []
own = []
mrubyc_calls = []

tree.value.statements.body.each do |top|
  if mrubyc_branch?(top)
    walk(top.statements) { |n| mrubyc_calls << n if n.is_a?(Prism::CallNode) }
  else
    walk(top) { |n| mrubyc_calls << n if n.is_a?(Prism::CallNode) }
  end
end

walk(tree.value) do |n|
  own << n.name.to_s if n.is_a?(Prism::DefNode)
  problems << "#{n.location.start_line}: #{n.class.name.split('::').last} is outside the mruby/c subset" if FORBIDDEN.any? { |k| n.is_a?(k) }
  if n.is_a?(Prism::IntegerNode) && !INT32.cover?(n.value)
    problems << "#{n.location.start_line}: integer literal #{n.value} does not load on a 32-bit mruby/c"
  end
end

available = Dir.glob(File.join(mrubyc_dir, "src", "*.c")).flat_map do |f|
  File.read(f).scan(/METHOD\(\s*"([^"]+)"/).flatten
end
available += Dir.glob(File.join(mrubyc_dir, "mrblib", "*.rb")).flat_map do |f|
  File.read(f).scan(/^\s*def\s+(?:self\.)?([^\s(;]+)/).flatten
end

mrubyc_calls.each do |c|
  name = c.name.to_s
  next if VM_OPS.include?(name) || own.include?(name) || available.include?(name)
  problems << "#{c.location.start_line}: #{name} is not defined in mruby/c"
end

puts problems.uniq
abort "#{problems.uniq.size} problem(s)" unless problems.empty?
puts "subset check passed"

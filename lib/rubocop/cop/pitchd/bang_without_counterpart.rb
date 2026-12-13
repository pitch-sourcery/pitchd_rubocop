# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A domain verb is non-bang by default. The bang form exists only beside a
      # non-raising form of the same verb: `lock` returns false, `lock!` raises.
      # A lone `publish!` makes every caller wonder what `publish` would do.
      #
      # The cop sees only the class body it is in. A counterpart defined in a
      # concern is invisible to it; name such verbs in `AllowedMethods`.
      #
      # @example
      #   # bad — no `publish` anywhere in the class
      #   def publish!
      #     update!(published_at: Time.current)
      #   end
      #
      #   # good
      #   def publish
      #     update!(published_at: Time.current)
      #   end
      #
      #   # good — both forms
      #   def lock
      #     update(locked: true)
      #   end
      #
      #   def lock!
      #     update!(locked: true)
      #   end
      class BangWithoutCounterpart < Base
        include PublicMethods
        include AllowedMethods

        MSG = "`%<name>s` has no non-bang `%<base>s` beside it. Name the verb without the " \
              "bang; add a bang only alongside a form that returns false instead of raising."

        def on_class(node)
          check(node)
        end

        def on_module(node)
          check(node)
        end

        private

        def check(node)
          defined = instance_methods(node.body)

          public_defs(node.body).each do |method|
            name = method.method_name.to_s
            next unless method.def_type? && name.end_with?("!")
            next if allowed_method?(name)

            base = name.delete_suffix("!")
            next if defined.include?(base.to_sym)

            add_offense(method.loc.name, message: format(MSG, name: name, base: base))
          end
        end

        def alias_method?(node)
          node.respond_to?(:send_type?) && node.send_type? && node.method?(:alias_method) &&
            node.first_argument&.sym_type?
        end

        def instance_methods(body)
          return [] if body.nil?

          nodes = body.begin_type? ? body.children : [ body ]
          nodes.flat_map do |child|
            next [ child.method_name ] if child.respond_to?(:def_type?) && child.def_type?
            next [ child.new_identifier.value ] if child.respond_to?(:alias_type?) && child.alias_type?
            next [ child.first_argument.value ] if alias_method?(child)

            # `private def lock` and friends.
            child.respond_to?(:send_type?) && child.send_type? ? child.arguments.select(&:def_type?).map(&:method_name) : []
          end
        end
      end
    end
  end
end

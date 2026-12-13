# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # Do not patch the framework. A module prepended into `ActiveRecord::Base`
      # or a method defined on `ActionView::Base` changes every caller in the
      # app, outlives the reason it was added, and breaks on upgrade.
      #
      # Where Rails offers a hook, use it: `ActiveSupport.on_load` runs a block
      # when the framework class loads, and calls inside it are not flagged.
      #
      # @example
      #   # bad
      #   ActiveRecord::Base.prepend(SoftDelete)
      #   ActionView::Base.class_eval { def avatar_for(user) = ... }
      #
      #   # good — a concern the models that need it include
      #   class Article < ApplicationRecord
      #     include SoftDeletable
      #   end
      #
      #   # good — the framework's own hook
      #   ActiveSupport.on_load(:action_view) { include AvatarHelper }
      class FrameworkPatch < Base
        MSG = "Do not `%<method>s` into `%<target>s`; patching the framework changes every " \
              "caller. Use a concern, a subclass, or the configuration Rails offers."
        RESTRICT_ON_SEND = %i[
          prepend include extend class_eval module_eval class_exec module_exec
          alias_method define_method send __send__
        ].freeze
        PATCHES = (RESTRICT_ON_SEND - %i[send __send__]).freeze

        def_node_matcher :on_load_block?, "(block (send (const {nil? cbase} :ActiveSupport) :on_load ...) ...)"

        def on_send(node)
          method = patch_method(node)
          return if method.nil?
          return unless node.receiver&.const_type? && framework?(node.receiver)
          return if node.each_ancestor(:block).any? { |block| on_load_block?(block) }

          add_offense(node, message: format(MSG, method: method, target: node.receiver.const_name))
        end

        private

        # `Foo.send(:include, Bar)` is the same patch as `Foo.include(Bar)`.
        def patch_method(node)
          return node.method_name if PATCHES.include?(node.method_name)

          name = node.first_argument
          name.value.to_sym if (name&.sym_type? || name&.str_type?) && PATCHES.include?(name.value.to_sym)
        end

        def framework?(const)
          root = const.const_name.split("::").first
          namespaces.include?(root)
        end

        def namespaces
          @namespaces ||= Array(cop_config["Namespaces"]).map(&:to_s)
        end
      end
    end
  end
end

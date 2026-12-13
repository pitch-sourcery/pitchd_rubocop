# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # What a class body names in its callback macros: `before_save :x`,
      # `after_commit :y, on: :create`, `around_action :z`. A method named there
      # is run by the framework rather than called as a verb, and a block passed
      # to the macro is a callback body itself.
      module CallbackMethods
        CALLBACK_MACRO = /\A(?:before|after|around)_[a-z_]+\z/

        private

        def callback_macro?(node)
          node.send_type? && node.receiver.nil? && CALLBACK_MACRO.match?(node.method_name.to_s)
        end

        # Symbols passed to callback macros anywhere in `scope`, including inside
        # an `included do … end` block of a concern.
        def callback_method_names(scope)
          return [] if scope.nil?

          scope.each_node(:send).select { |send| callback_macro?(send) }.flat_map do |send|
            send.arguments.select(&:sym_type?).map(&:value)
          end
        end

        def callback_block?(block)
          block.block_type? && callback_macro?(block.send_node)
        end
      end
    end
  end
end

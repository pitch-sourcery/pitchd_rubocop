# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # `authorize` belongs in the action, beside the record it guards, where a
      # reader of the action sees it. A `before_action` is for authentication
      # and finders.
      #
      # Flags a `before_action` block that calls `authorize`, and a
      # `before_action :name` whose method in the same class does nothing but
      # call `authorize`.
      #
      # @example
      #   # bad
      #   before_action :authorize_article
      #
      #   def authorize_article
      #     authorize @article
      #   end
      #
      #   # good
      #   def update
      #     authorize @article
      #     ...
      #   end
      class AuthorizeInBeforeAction < Base
        MSG = "Call `authorize` in the action, beside the record it guards, not from a " \
              "`before_action`. Keep `before_action` for authentication and finders."
        MACROS = %i[before_action prepend_before_action append_before_action].freeze
        RESTRICT_ON_SEND = MACROS

        def on_send(node)
          return unless node.receiver.nil?

          check_block(node.block_node) if node.block_literal?
          check_named(node)
        end

        private

        def check_block(block)
          return unless block.each_descendant(:send).any? { |send| authorize?(send) }

          add_offense(block.send_node)
        end

        def check_named(node)
          body = class_body(node)
          return if body.nil?

          node.arguments.select(&:sym_type?).each do |name|
            method = body.each_child_node(:def).find { |defn| defn.method?(name.value) }
            add_offense(name) if method && authorize?(method.body)
          end
        end

        def class_body(node)
          node.each_ancestor(:class, :module).first&.body
        end

        def authorize?(node)
          node&.send_type? && node.receiver.nil? && node.method?(:authorize)
        end
      end
    end
  end
end

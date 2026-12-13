# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # Domain code names what it works on. Reflection (`reflect_on_all_associations`,
      # `columns_hash`, `descendants`) discovers it at runtime instead, so a new
      # association or subclass silently joins behaviour nobody decided it
      # should have, and a reader cannot see from the code what is included.
      #
      # @example
      #   # bad
      #   self.class.reflect_on_all_associations(:has_many).each { |assoc| copy(assoc.name) }
      #
      #   # good — the copy names what it copies
      #   def duplicate
      #     dup.tap { |copy| copy.tags = tags }
      #   end
      class DomainReflection < Base
        MSG = "Do not discover the domain through `%<name>s`. Name the associations, columns, " \
              "or classes this code works on."
        MSG_OBJECT_SPACE = "Do not search `ObjectSpace` from domain code. Name the objects this code works on."

        def on_send(node)
          return unless forbidden_methods.include?(node.method_name.to_s)

          add_offense(node.loc.selector, message: format(MSG, name: node.method_name))
        end
        alias on_csend on_send

        def on_const(node)
          return unless node.short_name == :ObjectSpace && (node.namespace.nil? || node.namespace.cbase_type?)

          add_offense(node, message: MSG_OBJECT_SPACE)
        end

        private

        def forbidden_methods
          @forbidden_methods ||= Array(cop_config["ForbiddenMethods"]).map(&:to_s)
        end
      end
    end
  end
end

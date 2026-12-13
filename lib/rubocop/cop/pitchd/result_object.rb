# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # An operation returns the record it made or changed, or raises. A
      # `Result` wrapper makes every caller unpack and branch on a success flag
      # that an exception already carries.
      #
      # A small `Data.define` summary from a bulk operation is fine: only a
      # constant named `Result`, or ending in `Result`, is flagged.
      #
      # @example
      #   # bad
      #   Result = Struct.new(:success, :record, :errors)
      #
      #   class ImportResult
      #   end
      #
      #   # good
      #   def publish
      #     publications.create!(publisher: Current.user)
      #   end
      class ResultObject < Base
        MSG = "Return the record you created or changed, or raise. Do not wrap an outcome " \
              "in a `%<name>s` object."
        NAME = /Result\z/

        def_node_matcher :value_object?, <<~PATTERN
          {
            (send (const {nil? cbase} {:Struct :Data}) {:new :define} ...)
            (block (send (const {nil? cbase} {:Struct :Data}) {:new :define} ...) ...)
          }
        PATTERN

        def on_class(node)
          check(node.identifier)
        end

        def on_casgn(node)
          check(node, name: node.name) if node.expression && value_object?(node.expression)
        end

        private

        def check(node, name: node.short_name)
          return unless NAME.match?(name.to_s)

          add_offense(node, message: format(MSG, name: name))
        end
      end
    end
  end
end

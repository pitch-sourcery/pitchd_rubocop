# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # The columns a migration adds, as [name node, type] pairs, from the forms
      # Rails offers: `add_column :table, :name, :type`, `t.column :name, :type`,
      # and `t.<type> :name, :other_name`.
      module ColumnDefinitions
        TYPES = %i[
          string text integer bigint float decimal numeric boolean date datetime time timestamp
          timestamptz json jsonb uuid binary
        ].freeze

        private

        def column_definitions(node)
          return [] unless node.send_type?

          if node.method?(:add_column) && node.receiver.nil?
            name, type = node.arguments[1], node.arguments[2]
            definition(name, type)
          elsif node.method?(:column) && !node.receiver.nil?
            name, type = node.arguments[0], node.arguments[1]
            definition(name, type)
          elsif TYPES.include?(node.method_name) && table_builder?(node.receiver)
            node.arguments.select { |argument| name_literal?(argument) }.map { |name| [ name, node.method_name ] }
          else
            []
          end
        end

        def definition(name, type)
          return [] unless name_literal?(name) && type&.sym_type?

          [ [ name, type.value ] ]
        end

        def name_literal?(node)
          node&.sym_type? || node&.str_type?
        end

        # `t` in `create_table :x do |t|` or `change_table :x do |t|`.
        def table_builder?(receiver)
          receiver&.lvar_type?
        end
      end
    end
  end
end

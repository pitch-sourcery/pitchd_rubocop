# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A boolean column is an adjective: `active`, `featured`, `locked`. The
      # `is_` prefix adds nothing, and Rails' generated `active?` reads better
      # than `is_active?`.
      #
      # @example
      #   # bad
      #   add_column :articles, :is_featured, :boolean, default: false, null: false
      #
      #   # good
      #   add_column :articles, :featured, :boolean, default: false, null: false
      class BooleanColumnPrefix < Base
        include ColumnDefinitions
        include MigrationCutoff

        MSG = "Name a boolean column as an adjective: `%<suggestion>s`, not `%<name>s`."

        def on_send(node)
          return if before_cutoff?

          column_definitions(node).each do |name, type|
            next unless type == :boolean && name.value.to_s.start_with?("is_")

            add_offense(name, message: format(MSG, name: name.value, suggestion: name.value.to_s.delete_prefix("is_")))
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A column's suffix says what it holds: `_at` for a moment
      # (`published_at`), `_on` for a calendar day (`due_on`). A reader, and a
      # scope, can then tell a timestamp from a date without the schema.
      #
      # @example
      #   # bad
      #   add_column :articles, :published, :datetime
      #   t.date :due_at
      #
      #   # good
      #   add_column :articles, :published_at, :datetime
      #   t.date :due_on
      class TimestampColumnSuffix < Base
        include ColumnDefinitions
        include MigrationCutoff

        MSG_TIME = "Name a datetime column with an `_at` suffix: `%<name>s` holds a moment."
        MSG_DATE = "Name a date column with an `_on` suffix: `%<name>s` holds a day."
        TIME_TYPES = %i[datetime timestamp timestamptz].freeze

        def on_send(node)
          return if before_cutoff?

          column_definitions(node).each do |name, type|
            message = message_for(name.value.to_s, type)
            add_offense(name, message: message) if message
          end
        end

        private

        def message_for(name, type)
          if TIME_TYPES.include?(type)
            format(MSG_TIME, name: name) unless name.end_with?("_at")
          elsif type == :date
            format(MSG_DATE, name: name) unless name.end_with?("_on")
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # Adding an index to a table that already holds rows locks it against
      # writes for as long as the build takes. Build it with
      # `algorithm: :concurrently`, which Postgres cannot do inside a
      # transaction, so the migration also calls `disable_ddl_transaction!`.
      #
      # An index on a table the same migration creates is built while the table
      # is empty, so it is not flagged.
      #
      # @example
      #   # bad
      #   class AddIndexToArticlesOnPublishedAt < ActiveRecord::Migration[8.0]
      #     def change
      #       add_index :articles, :published_at
      #     end
      #   end
      #
      #   # good
      #   class AddIndexToArticlesOnPublishedAt < ActiveRecord::Migration[8.0]
      #     disable_ddl_transaction!
      #
      #     def change
      #       add_index :articles, :published_at, algorithm: :concurrently
      #     end
      #   end
      class NonConcurrentIndex < Base
        include MigrationCutoff

        MSG = "Add an index to an existing table with `algorithm: :concurrently`, and call " \
              "`disable_ddl_transaction!` in the migration. A plain build locks the table against writes."
        MSG_TRANSACTION = "A concurrent index cannot be built inside a transaction. Call " \
                          "`disable_ddl_transaction!` in the migration."
        RESTRICT_ON_SEND = %i[add_index].freeze

        def_node_matcher :concurrently?, <<~PATTERN
          (send nil? :add_index ... (hash <(pair (sym :algorithm) (sym :concurrently)) ...>))
        PATTERN

        def_node_search :created_tables, "(send nil? :create_table ({sym str} $_) ...)"
        def_node_search :ddl_transaction_disabled?, "(send nil? :disable_ddl_transaction!)"

        def on_send(node)
          return if before_cutoff? || !node.receiver.nil?

          table = node.first_argument
          return unless table&.sym_type? || table&.str_type?
          return if created_tables(processed_source.ast).map(&:to_s).include?(table.value.to_s)

          if !concurrently?(node)
            add_offense(node)
          elsif !ddl_transaction_disabled?(processed_source.ast)
            add_offense(node, message: MSG_TRANSACTION)
          end
        end
      end
    end
  end
end

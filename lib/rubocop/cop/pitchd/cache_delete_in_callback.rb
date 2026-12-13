# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A cache entry expires by its key, not by hand. The key carries the
      # record's `updated_at`, so a change writes a new key and the store
      # evicts the old one. A `Rails.cache.delete` in a callback misses every
      # write that skips the callback, and every key it did not know to delete.
      #
      # Flags the call in a callback block, and in a method a callback macro in
      # the same class names.
      #
      # @example
      #   # bad
      #   after_save :expire_cache
      #
      #   def expire_cache
      #     Rails.cache.delete([ "article", id ])
      #   end
      #
      #   # good — the key changes with the record
      #   belongs_to :board, touch: true
      class CacheDeleteInCallback < Base
        include CallbackMethods

        MSG = "Do not expire a cache by hand in a callback. Key the entry on the record " \
              "(its `cache_key_with_version`), and use `touch: true` to bump a parent."
        RESTRICT_ON_SEND = %i[delete delete_matched delete_multi].freeze

        def_node_matcher :rails_cache?, "(send (const {nil? cbase} :Rails) :cache)"

        def on_send(node)
          return unless rails_cache?(node.receiver)
          return unless in_callback?(node)

          add_offense(node)
        end

        private

        def in_callback?(node)
          return true if node.each_ancestor(:block).any? { |block| callback_block?(block) }

          method = node.each_ancestor(:def).first
          return false if method.nil?

          scope = method.each_ancestor(:class, :module).first
          callback_method_names(scope).include?(method.method_name)
        end
      end
    end
  end
end

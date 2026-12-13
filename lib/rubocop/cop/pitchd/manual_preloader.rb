# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # `ActiveRecord::Associations::Preloader` is the internal that `includes`
      # drives. Calling it by hand fixes an N+1 far from the query that caused
      # it, on records that were loaded without what their reader needs.
      #
      # @example
      #   # bad
      #   ActiveRecord::Associations::Preloader.new(records: articles, associations: :author).call
      #
      #   # good — in the controller
      #   @articles = Article.includes(:author)
      class ManualPreloader < Base
        MSG = "Do not call `ActiveRecord::Associations::Preloader`. Eager-load with `includes` " \
              "where the records are queried, and pass them on."

        def_node_matcher :preloader?, <<~PATTERN
          (const (const (const {nil? cbase} :ActiveRecord) :Associations) :Preloader)
        PATTERN

        def on_const(node)
          add_offense(node) if preloader?(node)
        end
      end
    end
  end
end

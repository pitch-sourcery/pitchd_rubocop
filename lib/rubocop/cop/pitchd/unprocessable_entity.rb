# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # 422 is `:unprocessable_content`. Rack renamed it, and the old
      # `:unprocessable_entity` symbol is deprecated. `Rails/HttpStatus` turns a
      # bare 422 into the new name but leaves the old symbol alone.
      #
      # @example
      #   # bad
      #   render :new, status: :unprocessable_entity
      #   expect(response).to have_http_status(:unprocessable_entity)
      #
      #   # good
      #   render :new, status: :unprocessable_content
      class UnprocessableEntity < Base
        extend AutoCorrector

        MSG = "Use `:unprocessable_content`; Rack deprecated `:unprocessable_entity`."

        def on_sym(node)
          return unless node.value == :unprocessable_entity

          add_offense(node) { |corrector| corrector.replace(node, ":unprocessable_content") }
        end
      end
    end
  end
end

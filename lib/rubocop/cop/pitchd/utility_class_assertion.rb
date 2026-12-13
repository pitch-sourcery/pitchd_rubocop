# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A spec finds elements by label, role, or text, never by a styling
      # class. A restyle that swaps `text-red-600` for `text-danger` changes
      # nothing a user sees as behaviour, and turns the spec red.
      #
      # Only a selector whose class matches one of the `UtilityPatterns` is
      # flagged; a semantic class (`.card`) or a `data-` attribute passes.
      #
      # @example
      #   # bad
      #   expect(page).to have_css(".text-red-600", text: "Title can't be blank")
      #
      #   # good
      #   expect(page).to have_content("Title can't be blank")
      #   expect(page).to have_css("[data-role='error']", text: "Title can't be blank")
      class UtilityClassAssertion < Base
        MSG = "Do not locate an element by the styling class `.%<klass>s`. Find it by label, " \
              "role, text, or a `data-` attribute."
        RESTRICT_ON_SEND = %i[
          have_css have_selector have_no_css have_no_selector
          has_css? has_selector? has_no_css? has_no_selector? find all first
        ].freeze
        CLASS_TOKEN = /\.(-?[A-Za-z][\w\-:\/\[\]]*)/

        def on_send(node)
          selector = node.first_argument
          return unless selector&.str_type?

          klass = selector.value.scan(CLASS_TOKEN).flatten.find { |token| utility?(token) }
          add_offense(selector, message: format(MSG, klass: klass)) if klass
        end

        private

        def utility?(token)
          # A variant prefix (`hover:`, `md:`) styles too; judge the utility after it.
          utility = token.split(":").last
          patterns.any? { |pattern| pattern.match?(utility) }
        end

        def patterns
          @patterns ||= Array(cop_config["UtilityPatterns"]).map { |pattern| Regexp.new(pattern) }
        end
      end
    end
  end
end

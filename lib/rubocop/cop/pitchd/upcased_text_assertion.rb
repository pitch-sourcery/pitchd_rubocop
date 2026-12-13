# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A copy assertion names the text as the source writes it. Upcasing the
      # expectation, or matching it case-insensitively, passes whatever case the
      # page shows, so the assertion cannot catch a template that shouts or a
      # CSS `uppercase` that was lost.
      #
      # Where the page really shows different case through CSS, match through
      # the app's helper for visible text, which says so by name.
      #
      # @example
      #   # bad
      #   expect(page).to have_content(article.title.upcase)
      #   expect(page).to have_text(/published/i)
      #
      #   # good
      #   expect(page).to have_content(article.title)
      class UpcasedTextAssertion < Base
        MSG_UPCASE = "Do not upcase the expected text. Assert the copy in the case the source " \
                     "writes it."
        MSG_REGEXP = "Do not match copy case-insensitively. Assert the text in the case the " \
                     "source writes it."
        RESTRICT_ON_SEND = %i[have_content have_text have_no_content have_no_text include].freeze

        def on_send(node)
          argument = node.first_argument
          return if argument.nil?

          if upcased?(argument)
            add_offense(argument, message: MSG_UPCASE)
          elsif argument.regexp_type? && argument.regopt.children.include?(:i)
            add_offense(argument, message: MSG_REGEXP)
          end
        end

        private

        def upcased?(argument)
          argument.send_type? && %i[upcase upcase!].include?(argument.method_name)
        end
      end
    end
  end
end

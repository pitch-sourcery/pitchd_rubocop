# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # An example says what it sets up and what it checks through its names,
      # not through `# Arrange` / `# Act` / `# Assert` labels, or their
      # `# Given` / `# When` / `# Then` spelling. The labels mark where each step
      # starts and say nothing about what it does.
      #
      # Arrange, Act and Assert are reported even with text after them
      # (`# Assert - closed`). Given, When and Then begin ordinary sentences
      # (`# Given that it is always loaded, ...`), so they are reported only as
      # the whole comment, with or without a trailing colon.
      #
      # @example
      #   # bad
      #   it "closes the card" do
      #     # Arrange
      #     card = create(:card)
      #     # Act
      #     card.close
      #     # Assert
      #     expect(card).to be_closed
      #   end
      #
      #   # good
      #   it "closes the card" do
      #     card = create(:card)
      #
      #     card.close
      #
      #     expect(card).to be_closed
      #   end
      class ArrangeActAssertComment < Base
        MSG = "Drop the `%<label>s` label. Let the example's name and its `let` names say " \
              "what it sets up and checks."
        LABEL = /\A#+\s*(arrange|act|assert)\s*(?:[:.\-—]|\z)/i
        BARE_LABEL = /\A#+\s*(given|when|then)\s*:?\s*\z/i

        def on_new_investigation
          processed_source.comments.each do |comment|
            match = comment.text.match(LABEL) || comment.text.match(BARE_LABEL)
            add_offense(comment, message: format(MSG, label: match[1])) if match
          end
        end
      end
    end
  end
end

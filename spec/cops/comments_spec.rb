# frozen_string_literal: true

require "spec_helper"
require "cops/cop_helper"

RSpec.describe RuboCop::Cop::Pitchd::TodoComment, :config do
  it "flags each keyword, in any case" do
    expect_offense(<<~RUBY)
      # TODO: handle archived boards
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not leave `TODO` comments. Fix it now, or file it as a task or issue.
      # fixme later
      ^^^^^^^^^^^^^ Do not leave `FIXME` comments[...]
      boards # HACK
             ^^^^^^ Do not leave `HACK` comments[...]
    RUBY
  end

  it "leaves comments that mention the words in passing alone" do
    expect_no_offenses(<<~RUBY)
      # Records what is still to do (the todo list) for a board.
      # A Todo belongs to a board.
      todos
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::ArrangeActAssertComment, :config do
  it "flags the labels" do
    expect_offense(<<~RUBY)
      it "closes the card" do
        # Arrange
        ^^^^^^^^^ Drop the `Arrange` label. Let the example's name and its `let` names say what it sets up and checks.
        card = create(:card)
        # act:
        ^^^^^^ Drop the `act` label[...]
        card.close
        # Assert - closed
        ^^^^^^^^^^^^^^^^^ Drop the `Assert` label[...]
        expect(card).to be_closed
      end
    RUBY
  end

  it "flags a Given/When/Then label that is the whole comment" do
    expect_offense(<<~RUBY)
      it "closes the card" do
        # Given
        ^^^^^^^ Drop the `Given` label. Let the example's name and its `let` names say what it sets up and checks.
        card = create(:card)
        # when:
        ^^^^^^^ Drop the `when` label[...]
        card.close
        #  THEN :
        ^^^^^^^^^ Drop the `THEN` label[...]
        expect(card).to be_closed
      end
    RUBY
  end

  it "leaves Given/When/Then that begin a sentence alone" do
    expect_no_offenses(<<~RUBY)
      # Given that it is always loaded, keep this file light.
      # When the brand adds a session, the late agency takes it.
      # Then: nobody is choosing.
      card.close
    RUBY
  end

  it "leaves prose that starts with the same words alone" do
    expect_no_offenses(<<~RUBY)
      # Act as the board's owner, who may close it.
      # Assertions here read the rendered page.
      card.close
    RUBY
  end
end

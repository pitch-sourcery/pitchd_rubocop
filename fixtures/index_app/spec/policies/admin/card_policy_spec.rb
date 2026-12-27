# frozen_string_literal: true

RSpec.describe Admin::CardPolicy do
  it "permits anyone to see a card" do
    expect(described_class.new(nil, nil).show?).to be(true)
  end
end

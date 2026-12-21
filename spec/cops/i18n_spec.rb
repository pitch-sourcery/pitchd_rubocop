# frozen_string_literal: true

require "spec_helper"
require "cops/cop_helper"

RSpec.describe RuboCop::Cop::Pitchd::I18nScopeOption, :config do
  it "flags a scope on each translation method" do
    expect_offense(<<~RUBY)
      t("pending", scope: "admin.applications.status")
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Write the whole dotted key (`t("admin.applications.status.pending")`) instead of passing `scope:`, so a search for the key finds this call.
      translate(:pending, scope: [:admin, :status], count: 2)
                          ^^^^^^^^^^^^^^^^^^^^^^^^ Write the whole dotted key[...]
      I18n.t("headers", scope: EXPORT_SCOPE)
                        ^^^^^^^^^^^^^^^^^^^ Write the whole dotted key[...]
      ::I18n.translate(file, scope: copy)
                             ^^^^^^^^^^^ Write the whole dotted key[...]
    RUBY
  end

  context "with Ruby 3.1 hash shorthand" do
    let(:ruby_version) { 3.1 }

    it "flags `scope:` with no value" do
      expect_offense(<<~RUBY)
        t(file, scope:)
                ^^^^^^ Write the whole dotted key[...]
      RUBY
    end
  end

  it "accepts a dotted key" do
    expect_no_offenses(<<~RUBY)
      t("admin.applications.status.pending", count: 2)
      I18n.t("projects.questions_export.headers")
    RUBY
  end

  it "leaves other receivers and methods alone" do
    expect_no_offenses(<<~RUBY)
      Ransack.t(:name, scope: :search)
      where(id: ids).scoping(scope: :all)
      l(date, scope: :formats)
    RUBY
  end
end

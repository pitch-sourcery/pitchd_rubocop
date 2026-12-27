# frozen_string_literal: true

require "spec_helper"
require "cops/cop_helper"

RSpec.describe RuboCop::Cop::Pitchd::EnqueueOutsideCommit, :config do
  it "flags an enqueue inline in a non-commit callback" do
    expect_offense(<<~RUBY)
      class Article < ApplicationRecord
        after_create { NotifySubscribersJob.perform_later(id) }
        ^^^^^^^^^^^^ Enqueueing in `after_create` runs inside the transaction — the job can run before the commit, or after a rollback. Use `after_create_commit`.
      end
    RUBY
  end

  it "follows a callback through to the method it names" do
    expect_offense(<<~RUBY)
      class Article < ApplicationRecord
        after_save :notify_subscribers_later
        ^^^^^^^^^^ Enqueueing in `after_save` runs inside the transaction — the job can run before the commit, or after a rollback. Use `after_save_commit`.

        private
          def notify_subscribers_later
            NotifySubscribersJob.perform_later(id)
          end
      end
    RUBY
  end

  it "flags mail the same way as jobs" do
    expect_offense(<<~RUBY)
      class User < ApplicationRecord
        after_create :send_welcome
        ^^^^^^^^^^^^ Enqueueing in `after_create` runs inside the transaction — the job can run before the commit, or after a rollback. Use `after_create_commit`.

        private
          def send_welcome
            WelcomeMailer.with(user: self).welcome.deliver_later
          end
      end
    RUBY
  end

  it "accepts the commit variants" do
    expect_no_offenses(<<~RUBY)
      class Article < ApplicationRecord
        after_create_commit :notify_subscribers_later
        after_update_commit { BroadcastJob.perform_later(id) }

        private
          def notify_subscribers_later
            NotifySubscribersJob.perform_later(id)
          end
      end
    RUBY
  end

  it "accepts a non-commit callback that derives data rather than enqueueing" do
    expect_no_offenses(<<~RUBY)
      class Article < ApplicationRecord
        before_save :set_slug

        private
          def set_slug
            self.slug = title.parameterize
          end
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::MailerDeliverNow, :config do
  it "flags deliver_now and corrects it" do
    expect_offense(<<~RUBY)
      UserMailer.with(user: user).welcome.deliver_now
                                          ^^^^^^^^^^^ Use `deliver_later` so sending does not block the request.
    RUBY

    expect_correction(<<~RUBY)
      UserMailer.with(user: user).welcome.deliver_later
    RUBY
  end

  it "flags the bang form and corrects it to deliver_later!" do
    expect_offense(<<~RUBY)
      UserMailer.with(user: user).welcome.deliver_now!
                                          ^^^^^^^^^^^^ Use `deliver_later!` so sending does not block the request.
    RUBY

    expect_correction(<<~RUBY)
      UserMailer.with(user: user).welcome.deliver_later!
    RUBY
  end

  it "accepts deliver_later" do
    expect_no_offenses("UserMailer.with(user: user).welcome.deliver_later\n")
  end
end

RSpec.describe RuboCop::Cop::Pitchd::MigrationDataChange, :config do
  it "flags a backfill mixed into a schema change" do
    expect_offense(<<~RUBY)
      class AddSlugToArticles < ActiveRecord::Migration[8.0]
        def change
          add_column :articles, :slug, :string
          Article.update_all(slug: "")
                  ^^^^^^^^^^ `update_all` is a data change. Put the backfill in its own migration or a rake task, so the schema change stays instant.
        end
      end
    RUBY
  end

  it "accepts a migration that only changes the schema" do
    expect_no_offenses(<<~RUBY)
      class AddSlugToArticles < ActiveRecord::Migration[8.0]
        def change
          add_column :articles, :slug, :string
          add_index :articles, :slug, unique: true
        end
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::EnqueueOutsideCommit, "with the project index", :config do
  it "follows a callback into the method a concern defines" do
    model = <<~RUBY
      class Article < ApplicationRecord
        include Notifying
        after_save :notify_later
        ^^^^^^^^^^ Enqueueing in `after_save` runs inside the transaction — the job can run before the commit, or after a rollback. Use `after_save_commit`.
      end
    RUBY
    path = index_project({
      "app/models/concerns/notifying.rb" => "module Notifying\n  def notify_later\n    NotifySubscribersJob.perform_later(id)\n  end\nend\n",
      "app/models/article.rb" => model
    }, subject: "app/models/article.rb")

    expect_offense(model, path)
  end

  it "follows a concern's included-block callback into the method each includer defines" do
    concern = <<~RUBY
      module Notifying
        extend ActiveSupport::Concern

        included do
          after_create :notify_later
          ^^^^^^^^^^^^ Enqueueing in `after_create` runs inside the transaction — the job can run before the commit, or after a rollback. Use `after_create_commit`.
        end
      end
    RUBY
    path = index_project({
      "app/models/article.rb" => "class Article < ApplicationRecord\n  include Notifying\n\n  private\n    def notify_later\n      NotifySubscribersJob.perform_later(id)\n    end\nend\n",
      "app/models/concerns/notifying.rb" => concern
    }, subject: "app/models/concerns/notifying.rb")

    expect_offense(concern, path)
  end

  it "stays quiet when the method it finds elsewhere does not enqueue" do
    model = <<~RUBY
      class Article < ApplicationRecord
        include Sluggable
        after_save :refresh_slug
      end
    RUBY
    path = index_project({
      "app/models/concerns/sluggable.rb" => "module Sluggable\n  def refresh_slug\n    update_column(:slug, title.parameterize)\n  end\nend\n",
      "app/models/article.rb" => model
    }, subject: "app/models/article.rb")

    expect_no_offenses(model, path)
  end
end

RSpec.describe RuboCop::Cop::Pitchd::MailerWithoutPreview, :config do
  it "flags a mailer with no preview class" do
    mailer = <<~RUBY
      class UserMailer < ApplicationMailer
            ^^^^^^^^^^ `UserMailer` has no `UserMailerPreview`. Every mail is previewable in development.
        def welcome; end
      end
    RUBY
    path = index_project({ "app/mailers/user_mailer.rb" => mailer }, subject: "app/mailers/user_mailer.rb")

    expect_offense(mailer, path)
  end

  it "flags each mail the preview leaves out, wherever the preview lives" do
    mailer = <<~RUBY
      class UserMailer < ApplicationMailer
        def welcome; end
        def receipt; end
            ^^^^^^^ `UserMailer#receipt` has no method on `UserMailerPreview`.

        private
          def footer; end
      end
    RUBY
    path = index_project({
      "spec/mailers/previews/user_mailer_preview.rb" => "class UserMailerPreview < ActionMailer::Preview\n  def welcome; end\nend\n",
      "app/mailers/user_mailer.rb" => mailer
    }, subject: "app/mailers/user_mailer.rb")

    expect_offense(mailer, path)
  end

  it "flags a mailer inside a module, by its full name" do
    mailer = <<~RUBY
      module Admin
        class UserMailer < ApplicationMailer
              ^^^^^^^^^^ `Admin::UserMailer` has no `Admin::UserMailerPreview`. Every mail is previewable in development.
          def welcome; end
        end
      end
    RUBY
    path = index_project({
      "test/mailers/previews/user_mailer_preview.rb" => "class UserMailerPreview < ActionMailer::Preview\n  def welcome; end\nend\n",
      "app/mailers/admin/user_mailer.rb" => mailer
    }, subject: "app/mailers/admin/user_mailer.rb")

    expect_offense(mailer, path)
  end

  it "accepts a mailer inside a module whose preview has every mail" do
    mailer = "module Admin\n  class UserMailer < ApplicationMailer\n    def welcome; end\n  end\nend\n"
    path = index_project({
      "test/mailers/previews/admin/user_mailer_preview.rb" => "class Admin::UserMailerPreview < ActionMailer::Preview\n  def welcome; end\nend\n",
      "app/mailers/admin/user_mailer.rb" => mailer
    }, subject: "app/mailers/admin/user_mailer.rb")

    expect_no_offenses(mailer, path)
  end

  it "does nothing without the project index" do
    expect_no_offenses(<<~RUBY)
      class UserMailer < ApplicationMailer
        def welcome; end
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::UnreferencedMethod, :config do
  let(:cop_config) do
    { "AllowedMethods" => %w[initialize], "AllowedPatterns" => [ '\Ato_' ],
      "TemplateGlobs" => [ File.join(project, "app/views/**/*.erb") ] }
  end
  let(:model) do
    <<~RUBY
      class Article < ApplicationRecord
        def legacy_slug
          title.parameterize
        end
      end
    RUBY
  end

  it "flags a method nothing in the project mentions" do
    flagged = <<~RUBY
      class Article < ApplicationRecord
        def legacy_slug
            ^^^^^^^^^^^ Nothing in the project calls `legacy_slug` — no call, symbol, or template mentions it. Delete it, or name the caller RuboCop cannot see in `AllowedMethods`.
          title.parameterize
        end
      end
    RUBY
    path = index_project({ "app/models/article.rb" => flagged }, subject: "app/models/article.rb")

    expect_offense(flagged, path)
  end

  it "counts a call from any indexed file" do
    path = index_project({
      "app/models/article.rb" => model,
      "app/models/feed.rb" => "class Feed\n  def entries\n    Article.all.map { |article| article.legacy_slug }\n  end\nend\n"
    }, subject: "app/models/article.rb")

    expect_no_offenses(model, path)
  end

  it "counts the name as a symbol in another file, which is how callbacks and delegate name their targets" do
    path = index_project({
      "app/models/article.rb" => model,
      "app/models/post.rb" => "class Post < ApplicationRecord\n  delegate :legacy_slug, to: :article\nend\n"
    }, subject: "app/models/article.rb")

    expect_no_offenses(model, path)
  end

  it "counts a mention in a view template, which the index never sees" do
    FileUtils.mkdir_p(File.join(project, "app/views/articles"))
    File.write(File.join(project, "app/views/articles/show.html.erb"), "<p><%= @article.legacy_slug %></p>\n")
    path = index_project({ "app/models/article.rb" => model }, subject: "app/models/article.rb")

    expect_no_offenses(model, path)
  end

  it "leaves a policy's public predicates alone, since Pundit dispatches to them by name" do
    policy = <<~RUBY
      class ArticlePolicy < ApplicationPolicy
        def show?
          true
        end
      end
    RUBY
    path = index_project({ "app/policies/article_policy.rb" => policy }, subject: "app/policies/article_policy.rb")

    expect_no_offenses(policy, path)
  end

  it "leaves an override of an inherited method alone" do
    override = <<~RUBY
      class Article < Content
        def summary
          title
        end
      end
    RUBY
    path = index_project({
      "app/models/content.rb" => "class Content < ApplicationRecord\n  def summary\n    body.truncate(80)\n  end\nend\n",
      "app/models/article.rb" => override
    }, subject: "app/models/article.rb")

    expect_no_offenses(override, path)
  end

  it "does nothing without the project index" do
    expect_no_offenses(model)
  end
end

RSpec.describe RuboCop::Cop::Pitchd::SetterStyleMethod, :config do
  it "flags a public set_ or update_ method" do
    expect_offense(<<~RUBY)
      class Card < ApplicationRecord
        def set_status(status)
            ^^^^^^^^^^ `set_status` names the write, not the domain event. Name the verb (`close`, `publish`, `archive`) that says what happens.
          update!(status: status)
        end

        def update_flag
            ^^^^^^^^^^^ `update_flag` names the write[...]
        end
      end
    RUBY
  end

  it "leaves callback methods, private methods, and class methods alone" do
    expect_no_offenses(<<~RUBY)
      class Card < ApplicationRecord
        before_save :set_slug
        after_update_commit :update_search_index, if: :saved_change_to_title?

        def set_slug
          self.slug = title.parameterize
        end

        def update_search_index
        end

        def self.update_counts
        end

        private
          def update_board
          end
      end
    RUBY
  end

  it "reads callbacks from a concern's included block" do
    expect_no_offenses(<<~RUBY)
      module Sluggable
        extend ActiveSupport::Concern

        included do
          before_validation :set_slug
        end

        def set_slug
        end
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::BangWithoutCounterpart, :config do
  let(:cop_config) { { "AllowedMethods" => %w[archive!] } }

  it "flags a bang verb with no non-bang form beside it" do
    expect_offense(<<~RUBY)
      class Article < ApplicationRecord
        def publish!
            ^^^^^^^^ `publish!` has no non-bang `publish` beside it. Name the verb without the bang; add a bang only alongside a form that returns false instead of raising.
          update!(published_at: Time.current)
        end
      end
    RUBY
  end

  it "leaves a pair, an alias, an allowed method, and private methods alone" do
    expect_no_offenses(<<~RUBY)
      class Article < ApplicationRecord
        def lock
          update(locked: true)
        end

        def lock!
          update!(locked: true)
        end

        alias_method :close, :lock
        def close!
        end

        def archive!
        end

        private
          def touch_board!
          end
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::ConcernName, :config do
  it "flags a model concern that is not an adjective" do
    expect_offense(<<~RUBY, "app/models/concerns/field_length_limits.rb")
      module FieldLengthLimits
             ^^^^^^^^^^^^^^^^^ Name a model concern for what its includers can do, as an `-able` adjective of the verb: `Publishable`, `Taggable`.
      end
    RUBY
  end

  it "flags an adjective controller concern" do
    expect_offense(<<~RUBY, "app/controllers/concerns/searchable.rb")
      module Searchable
             ^^^^^^^^^^ Name a controller concern `{Parent}Scoped`, `Set{Detail}`, or a noun for the mechanism (`Authentication`). An `-able` adjective is a model concern's shape.
      end
    RUBY
  end

  it "flags the shapes no concern takes, in either layer" do
    expect_offense(<<~RUBY, "app/controllers/concerns/acknowledging.rb")
      module Acknowledging
             ^^^^^^^^^^^^^ A concern is never named with a `Has` prefix, a bare gerund, or a `Concern`, `Behavior`, `Module`, or `Helper` suffix.
      end
    RUBY
    expect_offense(<<~RUBY, "app/models/concerns/has_publication.rb")
      module HasPublication
             ^^^^^^^^^^^^^^ A concern is never named[...]
      end
    RUBY
  end

  it "checks the module the file is named for, not its namespace" do
    expect_no_offenses(<<~RUBY, "app/models/concerns/card/closeable.rb")
      module Card
        module Closeable
        end
      end
    RUBY
  end

  it "leaves the conventional names alone" do
    expect_no_offenses("module Publishable\nend\n", "app/models/concerns/publishable.rb")
    expect_no_offenses("module BoardScoped\nend\n", "app/controllers/concerns/board_scoped.rb")
    expect_no_offenses("module SetLocale\nend\n", "app/controllers/concerns/set_locale.rb")
    expect_no_offenses("module Authentication\nend\n", "app/controllers/concerns/authentication.rb")
  end
end

RSpec.describe RuboCop::Cop::Pitchd::ResultObject, :config do
  it "flags Result classes and value objects" do
    expect_offense(<<~RUBY)
      class ImportResult
            ^^^^^^^^^^^^ Return the record you created or changed, or raise. Do not wrap an outcome in a `ImportResult` object.
      end
      Result = Struct.new(:success, :record)
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Return the record[...]
      PublishResult = Data.define(:record) do
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Return the record[...]
      end
    RUBY
  end

  it "leaves a bulk summary with another name alone" do
    expect_no_offenses(<<~RUBY)
      ImportSummary = Data.define(:created, :skipped)
      RESULT_LIMIT = 10
    RUBY
  end
end

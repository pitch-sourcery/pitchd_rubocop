# frozen_string_literal: true

require "spec_helper"
require "cops/cop_helper"

RSpec.describe RuboCop::Cop::Pitchd::FrameworkInternals, :config do
  it "flags a send to an underscored name, and a private send into another object" do
    expect_offense(<<~RUBY)
      public_send(:_run_save_callbacks)
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not call `_run_save_callbacks`: a leading underscore marks a framework internal. Use the public API.
      article.send(:normalize_title)
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not `send` a private method into another object. Give it a public method that says what the caller needs.
    RUBY
  end

  it "flags reading or writing another object's instance variables" do
    expect_offense(<<~RUBY)
      article.instance_variable_get(:@title)
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not use `instance_variable_get` on another object. Read and change it through its public methods.
    RUBY
  end

  it "flags internal reflection methods" do
    expect_offense(<<~RUBY)
      Article._save_callbacks.map(&:filter)
              ^^^^^^^^^^^^^^^ `_save_callbacks` is a framework internal. Use the public API it backs.
      Article._reflections
              ^^^^^^^^^^^^ `_reflections` is a framework internal[...]
    RUBY
  end

  it "flags Arel constants and arel_table, but not Arel.sql" do
    expect_offense(<<~RUBY)
      Article.arel_table[:published_at]
      ^^^^^^^^^^^^^^^^^^ Do not build queries with Arel; it is private API. Use `where`, ranges, and named scopes (`Arel.sql` for a trusted SQL fragment is fine).
      Arel::Nodes::SqlLiteral.new("1")
      ^^^^^^^^^^^^^^^^^^^^^^^ Do not build queries with Arel[...]
      order(Arel.sql("position NULLS LAST"))
    RUBY
  end

  it "flags SQL run through a connection" do
    expect_offense(<<~RUBY)
      ActiveRecord::Base.connection.execute("UPDATE articles SET x = 1")
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not run SQL through `connection.execute` in application code. Query through the model, or move the statement to a migration.
      connection.select_all("SELECT 1")
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not run SQL through `connection.select_all`[...]
    RUBY
  end

  it "leaves calls on self, public_send of public names, and dynamic names alone" do
    expect_no_offenses(<<~RUBY)
      send(:normalize_title)
      self.instance_variable_set(:@title, "x")
      article.public_send(:title)
      article.send(attribute)
      instance_eval { title }
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::FrameworkPatch, :config do
  it "flags patching a framework class" do
    expect_offense(<<~RUBY)
      ActiveRecord::Base.prepend(SoftDelete)
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not `prepend` into `ActiveRecord::Base`; patching the framework changes every caller. Use a concern, a subclass, or the configuration Rails offers.
      ActionView::Base.class_eval { def avatar_for(user); end }
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not `class_eval` into `ActionView::Base`[...]
      ActionMailer::MailDeliveryJob.send(:include, Retrying)
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not `include` into `ActionMailer::MailDeliveryJob`[...]
    RUBY
  end

  it "leaves the on_load hook, app classes, and includes in app classes alone" do
    expect_no_offenses(<<~RUBY)
      ActiveSupport.on_load(:action_view) { ActionView::Base.include(AvatarHelper) }
      Article.include(Publishable)
      include Publishable
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::DomainReflection, :config do
  it "flags reflection and ObjectSpace" do
    expect_offense(<<~RUBY)
      self.class.reflect_on_all_associations(:has_many)
                 ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not discover the domain through `reflect_on_all_associations`. Name the associations, columns, or classes this code works on.
      ApplicationRecord.descendants
                        ^^^^^^^^^^^ Do not discover the domain through `descendants`[...]
      ObjectSpace.each_object(Class)
      ^^^^^^^^^^^ Do not search `ObjectSpace` from domain code. Name the objects this code works on.
    RUBY
  end

  it "leaves named associations alone" do
    expect_no_offenses("article.comments.each(&:archive)\n")
  end
end

RSpec.describe RuboCop::Cop::Pitchd::ConcernBranchesOnIncluder, :config do
  it "flags asking self what it is, in an ActiveSupport::Concern" do
    expect_offense(<<~RUBY)
      module Publishable
        extend ActiveSupport::Concern

        def publish
          notify_board if is_a?(Card)
                          ^^^^^^^^^^^ This concern branches on which class includes it (`is_a?(Card)`). Keep only what is true for every includer; move the rest to the includers that need it.
          archive_old if respond_to?(:archive_old)
                         ^^^^^^^^^^^^^^^^^^^^^^^^^ This concern branches on which class includes it (`respond_to?(:archive_old)`)[...]
          ping if self.class.name == "Article"
                  ^^^^^^^^^^^^^^^ This concern branches on which class includes it (`self.class.name`)[...]
          ping if self.class == Article
                  ^^^^^^^^^^^^^^^^^^^^^ This concern branches on which class includes it (`self.class == Article`)[...]
        end
      end
    RUBY
  end

  it "flags case self.class in a file under concerns/" do
    expect_offense(<<~RUBY, "app/models/concerns/publishable.rb")
      module Publishable
        def label
          case self.class
          ^^^^^^^^^^^^^^^ This concern branches on which class includes it (`case self.class`)[...]
          when Card then "card"
          end
        end
      end
    RUBY
  end

  it "leaves questions about arguments, names in messages, and ordinary modules alone" do
    expect_no_offenses(<<~RUBY, "app/models/concerns/publishable.rb")
      module Publishable
        def publish(by:)
          raise ArgumentError, "\#{self.class.name} needs a user" unless by.is_a?(User)
        end
      end
    RUBY
    expect_no_offenses(<<~RUBY, "app/models/article.rb")
      class Article < ApplicationRecord
        def card?
          is_a?(Card)
        end
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::VagueMethodName, :config do
  it "flags a bare vague name" do
    expect_offense(<<~RUBY, "app/models/refund.rb")
      class Refund < ApplicationRecord
        def process
            ^^^^^^^ `process` alone does not say what the method does or returns. Name what it acts on or returns too (`refund_charges`, `billing_details`).
        end

        def self.sync
                 ^^^^ `sync` alone does not say[...]
        end
      end
    RUBY
  end

  it "leaves a job's perform, a controller's update, and named verbs alone" do
    expect_no_offenses(<<~RUBY, "app/jobs/refund_job.rb")
      class RefundJob < ApplicationJob
        def perform(id)
        end
      end
    RUBY
    expect_no_offenses(<<~RUBY, "app/controllers/concerns/wizard_step_flow.rb")
      module WizardStepFlow
        def update
        end
      end
    RUBY
    expect_no_offenses(<<~RUBY, "app/models/refund.rb")
      class Refund < ApplicationRecord
        def process_refund
        end
      end
    RUBY
  end
end

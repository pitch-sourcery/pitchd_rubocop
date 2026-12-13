# frozen_string_literal: true

require "spec_helper"
require "cops/cop_helper"

RSpec.describe RuboCop::Cop::Pitchd::BooleanColumnPrefix, :config do
  it "flags an is_ boolean in each form" do
    expect_offense(<<~RUBY)
      add_column :articles, :is_featured, :boolean, default: false
                            ^^^^^^^^^^^^ Name a boolean column as an adjective: `featured`, not `is_featured`.
      create_table :boards do |t|
        t.boolean :is_locked, default: false
                  ^^^^^^^^^^ Name a boolean column as an adjective: `locked`, not `is_locked`.
        t.column :is_public, :boolean
                 ^^^^^^^^^^ Name a boolean column as an adjective: `public`, not `is_public`.
      end
    RUBY
  end

  it "leaves adjectives and other types alone" do
    expect_no_offenses(<<~RUBY)
      add_column :articles, :featured, :boolean
      add_column :articles, :is_from, :string
    RUBY
  end

  context "with a CheckedSince cutoff" do
    let(:cop_config) { { "CheckedSince" => "20261213000000" } }

    it "skips a migration written before it" do
      expect_no_offenses("add_column :articles, :is_featured, :boolean\n", "db/migrate/20250101000000_add_featured.rb")
    end

    it "checks one written after it" do
      expect_offense(<<~RUBY, "db/migrate/20261214000000_add_featured.rb")
        add_column :articles, :is_featured, :boolean
                              ^^^^^^^^^^^^ Name a boolean column as an adjective[...]
      RUBY
    end
  end
end

RSpec.describe RuboCop::Cop::Pitchd::TimestampColumnSuffix, :config do
  it "flags a datetime without _at and a date without _on" do
    expect_offense(<<~RUBY)
      add_column :projects, :start_date, :datetime
                            ^^^^^^^^^^^ Name a datetime column with an `_at` suffix: `start_date` holds a moment.
      change_table :projects do |t|
        t.date :kickoff_date, :due_at
               ^^^^^^^^^^^^^ Name a date column with an `_on` suffix: `kickoff_date` holds a day.
                              ^^^^^^^ Name a date column with an `_on` suffix: `due_at` holds a day.
        t.timestamp :closed
                    ^^^^^^^ Name a datetime column with an `_at` suffix[...]
      end
    RUBY
  end

  it "leaves conforming names and Rails timestamps alone" do
    expect_no_offenses(<<~RUBY)
      create_table :projects do |t|
        t.datetime :published_at
        t.date :due_on
        t.timestamps
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::NonConcurrentIndex, :config do
  it "flags a plain index on an existing table" do
    expect_offense(<<~RUBY)
      class AddIndexToArticles < ActiveRecord::Migration[8.0]
        def change
          add_index :articles, :published_at
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Add an index to an existing table with `algorithm: :concurrently`, and call `disable_ddl_transaction!` in the migration. A plain build locks the table against writes.
        end
      end
    RUBY
  end

  it "flags a concurrent index inside a transaction" do
    expect_offense(<<~RUBY)
      class AddIndexToArticles < ActiveRecord::Migration[8.0]
        def change
          add_index :articles, :published_at, algorithm: :concurrently
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ A concurrent index cannot be built inside a transaction. Call `disable_ddl_transaction!` in the migration.
        end
      end
    RUBY
  end

  it "leaves a concurrent index with the transaction disabled alone" do
    expect_no_offenses(<<~RUBY)
      class AddIndexToArticles < ActiveRecord::Migration[8.0]
        disable_ddl_transaction!

        def change
          add_index :articles, :published_at, algorithm: :concurrently
        end
      end
    RUBY
  end

  it "leaves an index on a table the migration creates alone" do
    expect_no_offenses(<<~RUBY)
      class CreateBoards < ActiveRecord::Migration[8.0]
        def change
          create_table :boards do |t|
            t.string :name
          end
          add_index :boards, :name, unique: true
        end
      end
    RUBY
  end
end

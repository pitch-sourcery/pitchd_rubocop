# frozen_string_literal: true

require "spec_helper"
require "cops/cop_helper"

RSpec.describe RuboCop::Cop::Pitchd::ManualPreloader, :config do
  it "flags the preloader" do
    expect_offense(<<~RUBY)
      ActiveRecord::Associations::Preloader.new(records: articles, associations: :author).call
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not call `ActiveRecord::Associations::Preloader`. Eager-load with `includes` where the records are queried, and pass them on.
    RUBY
  end

  it "leaves includes alone" do
    expect_no_offenses("Article.includes(:author)\n")
  end
end

RSpec.describe RuboCop::Cop::Pitchd::CacheDeleteInCallback, :config do
  it "flags a delete in a method a callback names" do
    expect_offense(<<~RUBY)
      class Article < ApplicationRecord
        after_save :expire_cache

        private
          def expire_cache
            Rails.cache.delete([ "article", id ])
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not expire a cache by hand in a callback. Key the entry on the record (its `cache_key_with_version`), and use `touch: true` to bump a parent.
          end
      end
    RUBY
  end

  it "flags a delete in a callback block" do
    expect_offense(<<~RUBY)
      class Article < ApplicationRecord
        after_commit { Rails.cache.delete_matched("articles/*") }
                       ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not expire a cache by hand in a callback[...]
      end
    RUBY
  end

  it "leaves a delete outside callbacks, and other deletes, alone" do
    expect_no_offenses(<<~RUBY)
      class Article < ApplicationRecord
        after_save :touch_board

        def forget
          Rails.cache.delete(cache_key)
        end

        def touch_board
          tags.delete(stale_tag)
        end
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::TimeoutBlock, :config do
  it "flags Timeout.timeout" do
    expect_offense(<<~RUBY)
      Timeout.timeout(5) { http.get(url) }
      ^^^^^^^^^^^^^^^^^^ Do not use `Timeout.timeout`; it can interrupt the block anywhere. Use the client's own timeout options (`open_timeout`, `read_timeout`).
      ::Timeout.timeout(5) { work }
      ^^^^^^^^^^^^^^^^^^^^ Do not use `Timeout.timeout`[...]
    RUBY
  end

  it "leaves a client's own timeout alone" do
    expect_no_offenses("Net::HTTP.start(host, read_timeout: 5)\nclient.timeout(5)\n")
  end
end

# frozen_string_literal: true

require "spec_helper"
require "cops/cop_helper"

RSpec.describe RuboCop::Cop::Pitchd::PerformNow, :config do
  it "flags running a job inline" do
    expect_offense(<<~RUBY)
      NotifySubscribersJob.perform_now(article.id)
                           ^^^^^^^^^^^ Do not run a job inline in application code. Enqueue it with `perform_later`; `perform_now` blocks the caller and skips the queue's retries.
    RUBY
  end

  it "leaves enqueueing alone" do
    expect_no_offenses("NotifySubscribersJob.perform_later(article.id)\n")
  end
end

RSpec.describe RuboCop::Cop::Pitchd::JobRecordArgument, :config do
  it "flags self and an instance variable" do
    expect_offense(<<~RUBY)
      NotifySubscribersJob.perform_later(self)
                                         ^^^^ Pass `self.id`, not the record: it can change or be deleted before the job runs, and the job must read it again in `perform`.
      NotifySubscribersJob.set(wait: 5.minutes).perform_later(@article)
                                                              ^^^^^^^^ Pass `@article.id`, not the record[...]
    RUBY
  end

  it "flags a keyword value and a local assigned from a finder earlier in the method" do
    expect_offense(<<~RUBY)
      def create
        article = Article.find(params[:id])
        NotifySubscribersJob.perform_later(article, notify: @board)
                                           ^^^^^^^ Pass `article.id`, not the record[...]
                                                            ^^^^^^ Pass `@board.id`, not the record[...]
      end
    RUBY
  end

  it "leaves ids, locals it cannot trace, and mailers alone" do
    expect_no_offenses(<<~RUBY)
      def create
        NotifySubscribersJob.perform_later(@article.id)
        NotifySubscribersJob.perform_later(article)
        count = Article.count
        NotifySubscribersJob.perform_later(count)
        ArticleMailer.with(article: @article).published.deliver_later
      end
    RUBY
  end

  it "does not count a finder assigned after the enqueue" do
    expect_no_offenses(<<~RUBY)
      def create
        NotifySubscribersJob.perform_later(article)
        article = Article.find(1)
      end
    RUBY
  end
end

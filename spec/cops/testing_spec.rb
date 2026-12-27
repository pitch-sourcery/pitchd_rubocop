# frozen_string_literal: true

require "spec_helper"
require "cops/cop_helper"

RSpec.describe RuboCop::Cop::Pitchd::SpecSleep, :config do
  it "flags a sleep" do
    expect_offense(<<~RUBY)
      click_button "Publish"
      sleep 2
      ^^^^^^^ Do not `sleep` in a spec. Capybara matchers already wait; otherwise assert on the state you are waiting for.
    RUBY
  end

  it "leaves a sleep on an explicit receiver alone" do
    expect_no_offenses("clock.sleep(2)\n")
  end
end

RSpec.describe RuboCop::Cop::Pitchd::FactoryCallInSpecSupport, :config do
  it "flags a support helper that builds a record" do
    expect_offense(<<~RUBY)
      module AccountHelper
        def create_account_with_owner
          owner = create(:user)
                  ^^^^^^^^^^^^^ `create` builds a record in spec/support/. A record in a state is a factory trait; an arrangement is inline in the example or private to its spec file. Support files only drive the app.
          create(:account, owner: owner)
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `create` builds a record in spec/support/. A record in a state is a factory trait; an arrangement is inline in the example or private to its spec file. Support files only drive the app.
        end
      end
    RUBY
  end

  it "flags the explicit FactoryBot receiver and the non-persisting forms" do
    expect_offense(<<~RUBY)
      def published_article
        FactoryBot.build_stubbed(:article, :published)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `build_stubbed` builds a record in spec/support/. A record in a state is a factory trait; an arrangement is inline in the example or private to its spec file. Support files only drive the app.
      end
    RUBY
  end

  it "leaves a helper that drives the app alone, even when the app creates a record on the way" do
    # A conventional sign-in helper: a session created through the app's code
    # is the app being driven, not test data being built.
    expect_no_offenses(<<~RUBY)
      module AuthenticationHelper
        def sign_in(user)
          session = user.sessions.create!
          cookies.signed[:session_id] = session.id
        end

        def as_user(user, &block)
          Current.set(user: user, &block)
        end
      end
    RUBY
  end

  it "leaves create on another receiver alone" do
    expect_no_offenses("Rails.cache.create(:key)
Article.create(title: \"x\")
")
  end
end

RSpec.describe RuboCop::Cop::Pitchd::StubbedSubject, :config do
  it "flags allow_any_instance_of" do
    expect_offense(<<~RUBY)
      allow_any_instance_of(Article).to receive(:published?).and_return(true)
      ^^^^^^^^^^^^^^^^^^^^^ `allow_any_instance_of` stubs every instance in the process. Use a real record, or inject the dependency.
    RUBY
  end

  it "flags stubbing the subject under test" do
    expect_offense(<<~RUBY)
      allow(described_class).to receive(:new).and_return(double)
      ^^^^^^^^^^^^^^^^^^^^^^ Stubbing `described_class` tests the stub, not the subject. Exercise the real object.
    RUBY
  end

  it "accepts an ordinary assertion about described_class" do
    expect_no_offenses("expect(described_class).to eq(Article)\n")
  end

  it "accepts stubbing a genuine collaborator" do
    expect_no_offenses("allow(payment_gateway).to receive(:charge).and_return(true)\n")
  end
end

RSpec.describe RuboCop::Cop::Pitchd::ViewSpec, :config do
  it "flags a view-typed example group" do
    expect_offense(<<~RUBY)
      RSpec.describe "articles/show", type: :view do
                                      ^^^^^^^^^^^ View specs are never written. Test rendering through a request spec, where the assigns are the ones the app really builds.
      end
    RUBY
  end

  it "flags anything living under spec/views" do
    expect_offense(<<~RUBY, "spec/views/articles/show.html.erb_spec.rb")
      RSpec.describe "articles/show" do
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ spec/views/ holds view specs, which are never written. Move these to spec/requests/ and assert on `response.body`.
      end
    RUBY
  end

  it "accepts a request spec" do
    expect_no_offenses(<<~RUBY, "spec/requests/articles_spec.rb")
      RSpec.describe "Articles", type: :request do
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::UnanchoredAbsence, :config do
  let(:cop_config) do
    {
      "DocumentSubjects" => %w[page response last_response rendered],
      "DocumentMatchers" => %w[have_content have_link have_button have_http_status],
      "ActionMethods" => %w[visit get post patch click_on fill_in]
    }
  end

  it "flags an absence read off a page" do
    expect_offense(<<~RUBY)
      it "does not show the excluded agency" do
      ^^ This example asserts only absences, and what it looks at can be absent for reasons the example is not about — a redirect, a blank render, a 500 all pass. Anchor it with one assertion that goes red when the request breaks, and keep the `not_to`. An assertion that cannot fail is not an anchor.
        visit agencies_path

        expect(page).not_to have_link("New Excluded Agency")
      end
    RUBY
  end

  it "flags an absence read off a response body" do
    expect_offense(<<~RUBY)
      it "hides the edit link from a reader" do
      ^^ This example asserts only absences, and what it looks at can be absent for reasons the example is not about — a redirect, a blank render, a 500 all pass. Anchor it with one assertion that goes red when the request breaks, and keep the `not_to`. An assertion that cannot fail is not an anchor.
        get article_path(article)

        expect(response.body).not_to include("Edit article")
      end
    RUBY
  end

  it "flags a status the request is not supposed to return" do
    # Every status but 403 passes, including the 500 that means the app broke.
    expect_offense(<<~RUBY)
      it "does not forbid the author" do
      ^^ This example asserts only absences, and what it looks at can be absent for reasons the example is not about — a redirect, a blank render, a 500 all pass. Anchor it with one assertion that goes red when the request breaks, and keep the `not_to`. An assertion that cannot fail is not an anchor.
        get edit_article_path(article)

        expect(response).not_to have_http_status(:forbidden)
      end
    RUBY
  end

  it "flags an unchanged count behind a request" do
    # The block form: `post` is the machinery, and a 500 leaves the count alone
    # exactly as a correctly-refused request does.
    expect_offense(<<~RUBY)
      it "does not create the article" do
      ^^ This example asserts only absences, and what it looks at can be absent for reasons the example is not about — a redirect, a blank render, a 500 all pass. Anchor it with one assertion that goes red when the request breaks, and keep the `not_to`. An assertion that cannot fail is not an anchor.
        expect { post articles_path, params: { article: { title: "" } } }.not_to change(Article, :count)
      end
    RUBY
  end

  it "flags a reloaded record asserted only by what it is not" do
    expect_offense(<<~RUBY)
      it "does not promote the user" do
      ^^ This example asserts only absences, and what it looks at can be absent for reasons the example is not about — a redirect, a blank render, a 500 all pass. Anchor it with one assertion that goes red when the request breaks, and keep the `not_to`. An assertion that cannot fail is not an anchor.
        patch user_path(user), params: { user: { admin: true } }

        expect(user.reload).not_to be_admin
      end
    RUBY
  end

  it "accepts a policy denial, because the policy answered for itself" do
    # Nothing sits between the example and the verdict: a missing policy or a
    # missing method raises, so no unrelated failure can land on the passing side.
    expect_no_offenses(<<~RUBY)
      it "denies destroy to the account owner" do
        expect(policy).not_to permit(owner_context, account)
      end
    RUBY
  end

  it "accepts a predicate denial on a real record" do
    expect_no_offenses(<<~RUBY)
      it "leaves the article unpublished" do
        article = create(:article)

        expect(article).not_to be_published
      end
    RUBY
  end

  it "accepts a no-op proved by the absence of an exception" do
    expect_no_offenses(<<~RUBY)
      it "is a no-op when already open" do
        card = create(:card)

        expect { card.reopen }.not_to raise_error
      end
    RUBY
  end

  it "accepts a job that correctly enqueues nothing" do
    # `perform_now` runs the unit itself, and raises on the way past if it is
    # broken — a conventional job spec, which must stay clean.
    expect_no_offenses(<<~RUBY)
      it "does nothing when the article is unpublished" do
        article = create(:article)

        expect {
          described_class.perform_now(article.id)
        }.not_to have_enqueued_mail
      end
    RUBY
  end

  it "accepts an anchored absence" do
    expect_no_offenses(<<~RUBY)
      it "does not offer deleting to a reader" do
        visit article_path(article)

        expect(page).to have_content(article.title)
        expect(page).not_to have_button("Delete")
      end
    RUBY
  end

  it "leaves an example with no expectations alone" do
    # An empty or pending example is a different problem, and not this cop's.
    expect_no_offenses(<<~RUBY)
      it "is pending" do
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::TautologicalAssertion, :config do
  it "flags the padding that gets added to satisfy the absence rule" do
    expect_offense(<<~RUBY)
      expect(policy).to be_a(described_class)
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `expect(policy).to be_a(described_class)` cannot be turned red by any change to the application — it proves nothing, and it anchors nothing. Assert something the code could get wrong.
    RUBY
  end

  it "flags an assertion that the class under test exists" do
    expect_offense(<<~RUBY)
      expect(described_class).not_to be_nil
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `expect(described_class).not_to be_nil` cannot be turned red by any change to the application — it proves nothing, and it anchors nothing. Assert something the code could get wrong.
    RUBY
  end

  it "accepts a type assertion about something other than the class under test" do
    expect_no_offenses(<<~RUBY)
      expect(response.parsed_body).to be_a(Hash)
    RUBY
  end

  it "accepts an inheritance assertion, which a change can falsify" do
    expect_no_offenses(<<~RUBY)
      expect(described_class).to be < ApplicationPolicy
    RUBY
  end

  it "accepts the decision the policy made" do
    expect_no_offenses(<<~RUBY)
      expect(policy.destroy?).to be false
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::HttpStatusComparison, :config do
  it "flags a comparison standing in for a negative status assertion" do
    expect_offense(<<~RUBY)
      expect(response.status).to be < 403
                                 ^^^^^^^^ Assert the status, not a range around it: `have_http_status(:ok)`. A comparison also passes for every other status on its side of the number — if the behaviour is "not this status", write `not_to have_http_status(...)` with a positive assertion beside it.
    RUBY
  end

  it "flags a band of statuses" do
    expect_offense(<<~RUBY)
      expect(response.status).to be_between(200, 299)
                                 ^^^^^^^^^^^^^^^^^^^^ Assert the status, not a range around it: `have_http_status(:ok)`. A comparison also passes for every other status on its side of the number — if the behaviour is "not this status", write `not_to have_http_status(...)` with a positive assertion beside it.
    RUBY
  end

  it "flags the comparison wherever it is written, not just as a matcher" do
    expect_offense(<<~RUBY)
      expect(response.code.to_i < 400).to be true
             ^^^^^^^^^^^^^^^^^^^^^^^^ Assert the status, not a range around it: `have_http_status(:ok)`. A comparison also passes for every other status on its side of the number — if the behaviour is "not this status", write `not_to have_http_status(...)` with a positive assertion beside it.
    RUBY
  end

  it "flags a Capybara status the same way" do
    expect_offense(<<~RUBY)
      expect(page.status_code).to be >= 400
                                  ^^^^^^^^^ Assert the status, not a range around it: `have_http_status(:ok)`. A comparison also passes for every other status on its side of the number — if the behaviour is "not this status", write `not_to have_http_status(...)` with a positive assertion beside it.
    RUBY
  end

  it "accepts the status named exactly" do
    expect_no_offenses(<<~RUBY)
      expect(response).to have_http_status(:forbidden)
    RUBY
  end

  it "accepts a negative status assertion paired with a positive one" do
    expect_no_offenses(<<~RUBY)
      expect(response).to have_http_status(:ok)
      expect(response).not_to have_http_status(:forbidden)
    RUBY
  end

  it "leaves comparisons that have nothing to do with a status alone" do
    expect_no_offenses(<<~RUBY)
      expect(article.reload.version).to be > 1
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::IntentTag, :config do
  it "flags a tag with no clause" do
    expect_offense(<<~RUBY)
      it "replies", intent: "comment_threads" do
                            ^^^^^^^^^^^^^^^^^ Intent tags read `<capability>#I<n>`, naming a clause in docs/primitives/capabilities/ — for example `comment_threads#I2`.
      end
    RUBY
  end

  it "flags a clause id missing its I" do
    expect_offense(<<~RUBY)
      it "replies", intent: "comment_threads#2" do
                            ^^^^^^^^^^^^^^^^^^^ Intent tags read `<capability>#I<n>`, naming a clause in docs/primitives/capabilities/ — for example `comment_threads#I2`.
      end
    RUBY
  end

  it "flags a tag that is not a string" do
    expect_offense(<<~RUBY)
      it "replies", intent: :comment_threads do
                            ^^^^^^^^^^^^^^^^ Intent tags read `<capability>#I<n>`, naming a clause in docs/primitives/capabilities/ — for example `comment_threads#I2`.
      end
    RUBY
  end

  it "accepts a well-formed tag" do
    expect_no_offenses(<<~RUBY)
      it "replies", intent: "comment_threads#I2" do
      end
    RUBY
  end

  it "accepts a list of tags on one example" do
    expect_no_offenses(<<~RUBY)
      it "nests three deep", intent: %w[comment_threads#I2 comment_threads#I3] do
      end
    RUBY
  end

  it "flags a tag on a describe" do
    expect_offense(<<~RUBY)
      describe "threading", intent: "comment_threads#I2" do
      ^^^^^^^^ Tag the example that proves the clause, not `describe` — a group tag keeps resolving after the example it stood for is deleted.
      end
    RUBY
  end

  it "flags a tag on a context" do
    expect_offense(<<~RUBY)
      context "when nested", intent: %w[comment_threads#I2 comment_threads#I3] do
      ^^^^^^^ Tag the example that proves the clause, not `context` — a group tag keeps resolving after the example it stood for is deleted.
      end
    RUBY
  end

  it "flags a tag on RSpec.describe" do
    expect_offense(<<~RUBY)
      RSpec.describe "Comment threads", intent: "comment_threads#I2" do
            ^^^^^^^^ Tag the example that proves the clause, not `describe` — a group tag keeps resolving after the example it stood for is deleted.
      end
    RUBY
  end

  it "accepts a tag on any example alias" do
    expect_no_offenses(<<~RUBY)
      specify "replies", intent: "comment_threads#I2" do
      end

      scenario "replies", intent: "comment_threads#I2" do
      end
    RUBY
  end

  it "leaves an intent key in a hash literal alone" do
    # Not metadata: a hash in the body is a value the example builds, and the
    # placement rule has nothing to say about it.
    expect_no_offenses(<<~RUBY)
      let(:metadata) { { intent: "comment_threads#I2" } }
    RUBY
  end

  it "leaves an unrelated intent key alone" do
    # A hash key named `intent` in application code is not spec metadata; the
    # cop only runs over spec/ for exactly this reason.
    expect_no_offenses(<<~RUBY)
      it "records the reason", intent: "comment_threads#I1" do
        survey.update!(intent: params[:intent])
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::ExecutedOutsideOwnSpec, :config do
  let(:app) do
    {
      "app/jobs/notify_subscribers_job.rb" => "class NotifySubscribersJob < ApplicationJob\n  def perform(id); end\nend\n",
      "app/mailers/user_mailer.rb" => "class UserMailer < ApplicationMailer\n  def welcome; end\nend\n"
    }
  end

  it "flags a model spec running a job, and names the spec that owns the job" do
    spec = <<~RUBY
      RSpec.describe Article do
        it "notifies" do
          NotifySubscribersJob.perform_now(article.id)
                               ^^^^^^^^^^^ `NotifySubscribersJob` runs for real only in spec/jobs/notify_subscribers_job_spec.rb. Here, assert `have_enqueued_job`.
        end
      end
    RUBY
    path = index_project(app.merge("spec/models/article_spec.rb" => spec), subject: "spec/models/article_spec.rb")

    expect_offense(spec, path)
  end

  it "follows a parameterized mailer chain back to the mailer" do
    spec = <<~RUBY
      RSpec.describe Article do
        it "welcomes" do
          UserMailer.with(user: user).welcome.deliver_now
                                              ^^^^^^^^^^^ `UserMailer` runs for real only in spec/mailers/user_mailer_spec.rb. Here, assert `have_enqueued_mail`.
        end
      end
    RUBY
    path = index_project(app.merge("spec/models/article_spec.rb" => spec), subject: "spec/models/article_spec.rb")

    expect_offense(spec, path)
  end

  it "accepts the job's own spec running it, by constant or by described_class" do
    spec = <<~RUBY
      RSpec.describe NotifySubscribersJob do
        it "notifies" do
          NotifySubscribersJob.perform_now(1)
          described_class.perform_now(1)
        end
      end
    RUBY
    path = index_project(app.merge("spec/jobs/notify_subscribers_job_spec.rb" => spec), subject: "spec/jobs/notify_subscribers_job_spec.rb")

    expect_no_offenses(spec, path)
  end

  it "does nothing without the project index" do
    expect_no_offenses(<<~RUBY)
      NotifySubscribersJob.perform_now(1)
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::MissingOwnSpec, :config do
  let(:concern) do
    <<~RUBY
      module Publishable
             ^^^^^^^^^^^ `Publishable` has no spec under spec/models/concerns/. A concern with behaviour gets its own spec file — the single home for its contract.
        def publish; end
      end
    RUBY
  end

  it "flags a concern with behaviour that no spec under the mirrored directory describes" do
    # A model spec mentioning the concern is not the concern's spec.
    path = index_project({
      "spec/models/article_spec.rb" => "RSpec.describe Article do\n  it { expect(Article.include?(Publishable)).to be true }\nend\n",
      "app/models/concerns/publishable.rb" => concern
    }, subject: "app/models/concerns/publishable.rb")

    expect_offense(concern, path)
  end

  it "accepts a concern described from spec/models/concerns/" do
    concern = "module Publishable\n  def publish; end\nend\n"
    path = index_project({
      "spec/models/concerns/publishable_spec.rb" => "RSpec.describe Publishable do\nend\n",
      "app/models/concerns/publishable.rb" => concern
    }, subject: "app/models/concerns/publishable.rb")

    expect_no_offenses(concern, path)
  end

  it "leaves a concern with no methods alone — associations and scopes are not behaviour to specify" do
    concern = <<~RUBY
      module Publishable
        extend ActiveSupport::Concern

        included do
          has_one :publication
          scope :published, -> { joins(:publication) }
        end
      end
    RUBY
    path = index_project({ "app/models/concerns/publishable.rb" => concern }, subject: "app/models/concerns/publishable.rb")

    expect_no_offenses(concern, path)
  end

  it "flags a policy no spec/policies/ file describes" do
    policy = <<~RUBY
      class ArticlePolicy < ApplicationPolicy
            ^^^^^^^^^^^^^ `ArticlePolicy` has no spec under spec/policies/. Every policy gets a spec covering each role × action.
        def show?
          true
        end
      end
    RUBY
    path = index_project({ "app/policies/article_policy.rb" => policy }, subject: "app/policies/article_policy.rb")

    expect_offense(policy, path)
  end

  it "flags a policy inside modules, whatever else the mirrored directory describes" do
    policy = <<~RUBY
      module Brands
        module Projects
          class ScoringPolicy < ApplicationPolicy
                ^^^^^^^^^^^^^ `Brands::Projects::ScoringPolicy` has no spec under spec/policies/brands/projects/. Every policy gets a spec covering each role × action.
            def show?; end
          end
        end
      end
    RUBY
    path = index_project({
      "app/policies/brands/projects/pitch_policy.rb" => "module Brands\n  module Projects\n    class PitchPolicy; end\n  end\nend\n",
      "spec/policies/brands/projects/pitch_policy_spec.rb" => "RSpec.describe Brands::Projects::PitchPolicy do\nend\n",
      "app/policies/brands/projects/scoring_policy.rb" => policy
    }, subject: "app/policies/brands/projects/scoring_policy.rb")

    expect_offense(policy, path)
  end

  it "accepts a policy inside modules that its own spec describes" do
    policy = "module Brands\n  class ScoringPolicy < ApplicationPolicy\n    def show?; end\n  end\nend\n"
    path = index_project({
      "spec/policies/brands/scoring_policy_spec.rb" => "RSpec.describe Brands::ScoringPolicy do\nend\n",
      "app/policies/brands/scoring_policy.rb" => policy
    }, subject: "app/policies/brands/scoring_policy.rb")

    expect_no_offenses(policy, path)
  end

  it "asks for one spec per file, not one for each class nested in the policy" do
    policy = <<~RUBY
      module Brands
        class ScoringPolicy < ApplicationPolicy
          class Scope < ApplicationPolicy::Scope
            def resolve; end
          end
        end
      end
    RUBY
    path = index_project({
      "spec/policies/brands/scoring_policy_spec.rb" => "RSpec.describe Brands::ScoringPolicy do\nend\n",
      "app/policies/brands/scoring_policy.rb" => policy
    }, subject: "app/policies/brands/scoring_policy.rb")

    expect_no_offenses(policy, path)
  end

  it "matches a file to an acronym" do
    policy = <<~RUBY
      class APIKeyPolicy < ApplicationPolicy
            ^^^^^^^^^^^^ `APIKeyPolicy` has no spec under spec/policies/. Every policy gets a spec covering each role × action.
      end
    RUBY
    path = index_project({ "app/policies/api_key_policy.rb" => policy }, subject: "app/policies/api_key_policy.rb")

    expect_offense(policy, path)
  end

  it "names the concern, not the module around it" do
    concern = <<~RUBY
      module Brands
        module Decider
               ^^^^^^^ `Brands::Decider` has no spec under spec/policies/concerns/brands/. A concern with behaviour gets its own spec file — the single home for its contract.
          def decider?(project); end
        end
      end
    RUBY
    path = index_project({ "app/policies/concerns/brands/decider.rb" => concern }, subject: "app/policies/concerns/brands/decider.rb")

    expect_offense(concern, path)
  end

  [
    [ "after `private`", "private\n\n  def decider?; end\n  def curator?; end" ],
    [ "made private one by one", "private def decider?; end\n  def curator?; end\n  private :curator?" ],
    [ "after `protected`", "protected\n\n  def decider?; end" ]
  ].each do |how, body|
    it "leaves a concern alone when every method is #{how}: the specs of what includes it cover them" do
      concern = "module Decider\n  extend ActiveSupport::Concern\n\n  #{body}\nend\n"
      path = index_project({ "app/policies/concerns/decider.rb" => concern }, subject: "app/policies/concerns/decider.rb")

      expect_no_offenses(concern, path)
    end
  end

  it "counts a public class method that follows `private`" do
    concern = <<~RUBY
      module Publishable
             ^^^^^^^^^^^ `Publishable` has no spec under spec/models/concerns/. A concern with behaviour gets its own spec file — the single home for its contract.
        private

        def stamp; end

        class_methods do
          def publish_all; end
        end
      end
    RUBY
    path = index_project({ "app/models/concerns/publishable.rb" => concern }, subject: "app/models/concerns/publishable.rb")

    expect_offense(concern, path)
  end

  it "does nothing without the project index" do
    expect_no_offenses(<<~RUBY, "app/policies/article_policy.rb")
      class ArticlePolicy < ApplicationPolicy
        def show?
          true
        end
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::MisfiledSpec, :config do
  let(:app) { { "app/models/account/onboarding.rb" => "class Account::Onboarding\n  def complete; end\nend\n" } }

  it "flags a spec that is not where the constant's defining file says it belongs" do
    spec = <<~RUBY
      RSpec.describe Account::Onboarding do
                     ^^^^^^^^^^^^^^^^^^^ `Account::Onboarding` lives in app/models/account/onboarding.rb; its spec belongs at spec/models/account/onboarding_spec.rb.
      end
    RUBY
    path = index_project(app.merge("spec/models/account_onboarding_spec.rb" => spec), subject: "spec/models/account_onboarding_spec.rb")

    expect_offense(spec, path)
  end

  it "accepts the mirrored path" do
    spec = "RSpec.describe Account::Onboarding do\nend\n"
    path = index_project(app.merge("spec/models/account/onboarding_spec.rb" => spec), subject: "spec/models/account/onboarding_spec.rb")

    expect_no_offenses(spec, path)
  end

  it "leaves controllers alone — request specs describe them, and controller specs are never written" do
    spec = "RSpec.describe ArticlesController do\nend\n"
    path = index_project({
      "app/controllers/articles_controller.rb" => "class ArticlesController < ApplicationController\nend\n",
      "spec/requests/articles_spec.rb" => spec
    }, subject: "spec/requests/articles_spec.rb")

    expect_no_offenses(spec, path)
  end

  it "does nothing without the project index" do
    expect_no_offenses(<<~RUBY, "spec/models/wrong_spec.rb")
      RSpec.describe Account::Onboarding do
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::StubConst, :config do
  it "flags stub_const and stubbing ENV" do
    expect_offense(<<~RUBY)
      stub_const("Billing::TRIAL_DAYS", 3)
      ^^^^^^^^^^ Do not `stub_const`. Set the value through Rails credentials or test configuration, the way the app reads it.
      allow(ENV).to receive(:fetch).and_return("sk_test")
      ^^^^^^^^^^ Do not stub `ENV`. Set the value through Rails credentials or test configuration, the way the app reads it.
    RUBY
  end

  it "leaves other stubs alone" do
    expect_no_offenses("allow(clock).to receive(:now)\n")
  end
end

RSpec.describe RuboCop::Cop::Pitchd::ControllerSpec, :config do
  it "flags a controller-typed group" do
    expect_offense(<<~RUBY)
      RSpec.describe ArticlesController, type: :controller do
                                         ^^^^^^^^^^^^^^^^^ Controller specs are not written. Test the action through a request spec, which goes through routing and middleware.
      end
    RUBY
  end

  it "flags anything under spec/controllers" do
    expect_offense(<<~RUBY, "spec/controllers/concerns/attendees_editor_spec.rb")
      RSpec.describe AttendeesEditor do
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ spec/controllers/ holds controller specs, which are not written. Move these to spec/requests/ and drive the action by its path.
      end
    RUBY
  end

  it "leaves request specs alone" do
    expect_no_offenses("RSpec.describe \"Articles\", type: :request do\nend\n", "spec/requests/articles_spec.rb")
  end
end

RSpec.describe RuboCop::Cop::Pitchd::UtilityClassAssertion, :config do
  it "flags a selector on a utility class, variants included" do
    expect_offense(<<~RUBY)
      expect(page).to have_css(".text-red-600", text: "Title can't be blank")
                               ^^^^^^^^^^^^^^^ Do not locate an element by the styling class `.text-red-600`. Find it by label, role, text, or a `data-` attribute.
      expect(page).to have_selector("div.flex.items-center")
                                    ^^^^^^^^^^^^^^^^^^^^^^^ Do not locate an element by the styling class `.flex`[...]
      find("button.hover:bg-pitchd-black-700").click
           ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not locate an element by the styling class `.hover:bg-pitchd-black-700`[...]
      expect(page).to have_no_css(".px-4")
                                  ^^^^^^^ Do not locate an element by the styling class `.px-4`[...]
    RUBY
  end

  it "leaves semantic classes, data attributes, and roles alone" do
    expect_no_offenses(<<~RUBY)
      expect(page).to have_css(".text-block", text: "Hello")
      expect(page).to have_css("[data-role='error']")
      expect(page).to have_css(".card .title")
      expect(page).to have_selector(:button, "Save")
      expect(page).to have_css(".flexible-panel")
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::SystemSpecWithoutInteraction, :config do
  it "flags an example that visits and only asserts" do
    expect_offense(<<~RUBY)
      it "shows the article" do
      ^^^^^^^^^^^^^^^^^^^^^^ This example visits and only asserts. Without an interaction (`fill_in`, `click_*`, `select`, `check`, `attach_file`) it belongs in a request spec.
        visit article_path(article)
        within("main") { expect(page).to have_content(article.title) }
      end
    RUBY
  end

  it "leaves an example that interacts, directly or inside within, alone" do
    expect_no_offenses(<<~RUBY)
      it "publishes the article" do
        visit article_path(article)
        within("main") { click_on "Publish" }
        expect(page).to have_content("Published")
      end

      it "fills in the form" do
        visit new_article_path
        fill_in "Title", with: "Hello"
      end
    RUBY
  end

  it "counts a helper in the same file that interacts" do
    expect_no_offenses(<<~RUBY)
      def submit_passwords(password:)
        fill_in "Password", with: password
        confirm
      end

      def sign_up_with(password)
        submit_passwords(password: password)
      end

      it "signs the user in" do
        visit new_registration_path
        sign_up_with("secret")
        expect(page).to have_content("Welcome")
      end
    RUBY
  end

  it "counts a configured helper" do
    expect_no_offenses(<<~RUBY)
      it "accepts the invite" do
        visit invitation_path(invite)
        accept_invitation
      end
    RUBY
  end

  let(:cop_config) do
    { "InteractionMethods" => RuboCop::ConfigLoader.default_configuration
      .for_cop("Pitchd/SystemSpecWithoutInteraction")["InteractionMethods"] + %w[accept_invitation] }
  end
end

RSpec.describe RuboCop::Cop::Pitchd::UpcasedTextAssertion, :config do
  it "flags an upcased expectation and a case-insensitive regexp" do
    expect_offense(<<~RUBY)
      expect(page).to have_content(article.title.upcase)
                                   ^^^^^^^^^^^^^^^^^^^^ Do not upcase the expected text. Assert the copy in the case the source writes it.
      expect(response.body).to include(I18n.t("nav.home").upcase)
                                       ^^^^^^^^^^^^^^^^^^^^^^^^^ Do not upcase the expected text[...]
      expect(page).to have_text(/published/i)
                                ^^^^^^^^^^^^ Do not match copy case-insensitively. Assert the text in the case the source writes it.
    RUBY
  end

  it "leaves source-case text and case-sensitive regexps alone" do
    expect_no_offenses(<<~RUBY)
      expect(page).to have_content(article.title)
      expect(page).to have_text(/Published \\d+ days ago/)
      expect(page).to have_content(visible_text(article.title))
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::UnprocessableWithoutResubmit, :config do
  let(:cop_config) { { "RequestMethods" => %w[post patch put delete] } }

  it "flags a 422 after a single request" do
    expect_offense(<<~RUBY)
      it "rejects a blank title" do
        post articles_path, params: { article: { title: "" } }

        expect(response).to have_http_status(:unprocessable_content)
                            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ This example asserts a 422 after a single request. A 422 also passes for a re-rendered form the user could never resubmit (a verb the route does not serve, a lost record id). Send the corrected input as a second request and assert that it succeeds.
      end
    RUBY
  end

  it "flags the old symbol and the bare number too" do
    expect_offense(<<~RUBY)
      it "rejects a blank title" do
        expect { patch article_path(article), params: { article: { title: "" } } }.not_to change(Article, :count)
        expect(response).to have_http_status(:unprocessable_entity)
                            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ This example asserts a 422[...]
      end

      it "rejects a blank body" do
        put article_path(article), params: { article: { body: "" } }
        expect(response).to have_http_status(422)
                            ^^^^^^^^^^^^^^^^^^^^^ This example asserts a 422[...]
      end
    RUBY
  end

  it "flags a single request made through a helper defined in the file" do
    expect_offense(<<~RUBY)
      def submit(title)
        post articles_path, params: { article: { title: title } }
      end

      it "rejects a blank title" do
        submit("")
        expect(response).to have_http_status(:unprocessable_content)
                            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ This example asserts a 422[...]
      end
    RUBY
  end

  it "accepts an example that resubmits" do
    expect_no_offenses(<<~RUBY)
      it "rejects a blank title, then accepts the corrected one" do
        post articles_path, params: { article: { title: "" } }

        expect(response).to have_http_status(:unprocessable_content)

        post articles_path, params: { article: { title: "Second attempt" } }

        expect(response).to redirect_to(article_path(Article.last))
      end
    RUBY
  end

  it "counts a same-file helper called twice as two requests" do
    expect_no_offenses(<<~RUBY)
      def submit(title)
        post articles_path, params: { article: { title: title } }
      end

      it "rejects a blank title, then accepts the corrected one" do
        submit("")
        expect(response).to have_http_status(:unprocessable_content)
        submit("Second attempt")
        expect(response).to redirect_to(article_path(Article.last))
      end
    RUBY
  end

  it "leaves an example alone when the request is made outside its body" do
    expect_no_offenses(<<~RUBY)
      before { post articles_path, params: { article: { title: "" } } }

      it "rejects a blank title" do
        expect(response).to have_http_status(:unprocessable_content)
      end
    RUBY
  end

  it "leaves a request inside an iterator alone, since it may run more than once" do
    expect_no_offenses(<<~RUBY)
      it "rejects each blank title" do
        ["", " "].each do |title|
          post articles_path, params: { article: { title: title } }
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    RUBY
  end

  it "does not count a get as the resubmission" do
    expect_offense(<<~RUBY)
      it "rejects a blank title" do
        get new_article_path
        post articles_path, params: { article: { title: "" } }
        expect(response).to have_http_status(:unprocessable_content)
                            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ This example asserts a 422[...]
      end
    RUBY
  end

  it "leaves other statuses alone" do
    expect_no_offenses(<<~RUBY)
      it "creates the article" do
        post articles_path, params: { article: { title: "Title" } }
        expect(response).to have_http_status(:created)
      end
    RUBY
  end
end

RSpec.describe RuboCop::Cop::Pitchd::RequestSpecSavedState, :config do
  it "flags two expectations read through reload" do
    expect_offense(<<~RUBY)
      it "closes the card" do
      ^^^^^^^^^^^^^^^^^^^^ This request spec reads saved state back through `.reload` in 2 expectations. A request spec asserts the response and the authorization, plus at most one coarse assertion that the request took effect. Keep one, and move attributes, validations and edge cases to the model spec.
        post card_closure_path(card), params: { closure: { reason: "Done" } }

        expect(card.reload).to be_closed
        expect(card.reload.closure.reason).to eq("Done")
      end
    RUBY
  end

  it "flags one expectation that checks several attributes" do
    expect_offense(<<~RUBY)
      it "closes the card" do
      ^^^^^^^^^^^^^^^^^^^^ This request spec reads saved state back through `.reload` and checks several attributes at once.[...]
        post card_closure_path(card)

        expect(card.reload).to have_attributes(closed: true, reason: "Done")
      end
    RUBY
  end

  it "counts negated expectations and a reload inside the subject" do
    expect_offense(<<~RUBY)
      it "keeps the card open" do
      ^^^^^^^^^^^^^^^^^^^^^^^^ This request spec reads saved state back through `.reload` in 2 expectations.[...]
        post card_closure_path(card)

        expect(card.reload).not_to be_closed
        expect(card.reload.closure).to be_nil
      end
    RUBY
  end

  it "accepts one coarse assertion" do
    expect_no_offenses(<<~RUBY)
      it "closes the card" do
        post card_closure_path(card)

        expect(response).to redirect_to(card_path(card))
        expect(card.reload).to be_closed
      end
    RUBY
  end

  it "accepts one attribute through have_attributes" do
    expect_no_offenses(<<~RUBY)
      it "closes the card" do
        post card_closure_path(card)

        expect(card.reload).to have_attributes(closed: true)
      end
    RUBY
  end

  it "does not count reloads in the block form" do
    expect_no_offenses(<<~RUBY)
      it "closes the card" do
        expect { post card_closure_path(card) }.to change { card.reload.closed? }.to(true)
        expect(card.reload).to be_closed
      end
    RUBY
  end
end

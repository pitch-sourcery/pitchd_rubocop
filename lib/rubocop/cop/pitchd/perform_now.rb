# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # Application code enqueues; it does not run a job inline. `perform_now`
      # puts the job's whole body, and every slow call in it, inside the
      # request or the caller, and skips the retries the queue would give it.
      #
      # A job's own spec, a rake task, and a seed are where `perform_now` is
      # right: config scopes the cop to `app/`.
      #
      # @example
      #   # bad
      #   NotifySubscribersJob.perform_now(article.id)
      #
      #   # good
      #   NotifySubscribersJob.perform_later(article.id)
      class PerformNow < Base
        MSG = "Do not run a job inline in application code. Enqueue it with `perform_later`; " \
              "`perform_now` blocks the caller and skips the queue's retries."
        RESTRICT_ON_SEND = %i[perform_now].freeze

        def on_send(node)
          add_offense(node.loc.selector)
        end
      end
    end
  end
end

# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A controller denies through `authorize`, never by raising Pundit's error
      # itself. A manual raise is a second gate beside the policy: the rule it
      # checks lives in the controller, where the policy spec cannot see it.
      #
      # @example
      #   # bad
      #   raise Pundit::NotAuthorizedError unless @article.author == Current.user
      #
      #   # good — the policy holds the condition
      #   authorize @article
      class RaiseNotAuthorized < Base
        MSG = "Do not raise `Pundit::NotAuthorizedError` by hand. Call `authorize` " \
              "(with `policy_class:` if needed) and put the condition in the policy."
        RESTRICT_ON_SEND = %i[raise fail].freeze

        def_node_matcher :not_authorized_error?, <<~PATTERN
          {
            (const (const {nil? cbase} :Pundit) :NotAuthorizedError)
            (send (const (const {nil? cbase} :Pundit) :NotAuthorizedError) :new ...)
          }
        PATTERN

        def on_send(node)
          return unless node.receiver.nil?
          return unless node.first_argument && not_authorized_error?(node.first_argument)

          add_offense(node)
        end
      end
    end
  end
end

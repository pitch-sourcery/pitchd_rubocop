# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A spec configures the app the way the app reads its configuration. A
      # stubbed constant or `ENV` proves the code works against a value no
      # environment holds, and the next reader of the setting is untested.
      #
      # @example
      #   # bad
      #   stub_const("Billing::TRIAL_DAYS", 3)
      #   allow(ENV).to receive(:fetch).with("STRIPE_KEY").and_return("sk_test")
      #
      #   # good — config/environments/test.rb, or credentials for the test environment
      #   config.x.billing.trial_days = 3
      class StubConst < Base
        MSG_CONST = "Do not `stub_const`. Set the value through Rails credentials or test " \
                    "configuration, the way the app reads it."
        MSG_ENV = "Do not stub `ENV`. Set the value through Rails credentials or test " \
                  "configuration, the way the app reads it."
        RESTRICT_ON_SEND = %i[stub_const allow].freeze

        def_node_matcher :env?, "(const {nil? cbase} :ENV)"

        def on_send(node)
          return unless node.receiver.nil?

          if node.method?(:stub_const)
            add_offense(node.loc.selector, message: MSG_CONST)
          elsif node.first_argument && env?(node.first_argument)
            add_offense(node, message: MSG_ENV)
          end
        end
      end
    end
  end
end

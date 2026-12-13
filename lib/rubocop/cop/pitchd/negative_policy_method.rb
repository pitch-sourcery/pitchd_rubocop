# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A policy method states who may, not who may not. A body that is a
      # negation or an `unless` hides the grant behind its opposite; name the
      # positive condition as a predicate on the record or user instead.
      #
      # @example
      #   # bad
      #   def update?
      #     !user.banned?
      #   end
      #
      #   def destroy?
      #     true unless record.locked?
      #   end
      #
      #   # good
      #   def update?
      #     user.in_good_standing?
      #   end
      class NegativePolicyMethod < Base
        include PublicMethods

        MSG = "State the positive condition a policy method grants on. Name it as a predicate " \
              "(`user.in_good_standing?`, not `!user.banned?`) rather than negating."

        def on_class(node)
          public_defs(node.body).each do |method|
            next unless method.predicate_method?

            add_offense(method.body) if negative?(method.body)
          end
        end

        private

        def negative?(body)
          return false if body.nil?
          return body.unless? if body.if_type?

          body.send_type? && body.negation_method?
        end
      end
    end
  end
end

# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # The model spec owns state and its edge cases. A request spec asserts
      # the response and the authorization, and may make one coarse assertion
      # that the request took effect. Attributes, validations and edge cases
      # read back through `.reload` after a request are model examples.
      #
      # The cop reports an example with two or more expectations whose subject
      # calls `.reload`, or with one such expectation that checks more than one
      # attribute through `have_attributes`. The block form
      # (`expect { }.to change { record.reload.status }`) is not counted.
      #
      # @example
      #   # bad
      #   it "closes the card" do
      #     post card_closure_path(card), params: { closure: { reason: "Done" } }
      #
      #     expect(card.reload).to be_closed
      #     expect(card.reload.closure.reason).to eq("Done")
      #   end
      #
      #   # bad
      #   expect(card.reload).to have_attributes(closed: true, reason: "Done")
      #
      #   # good — one coarse effect; the model spec owns the rest
      #   it "closes the card" do
      #     post card_closure_path(card)
      #
      #     expect(response).to redirect_to(card_path(card))
      #     expect(card.reload).to be_closed
      #   end
      class RequestSpecSavedState < Base
        MSG = "This request spec reads saved state back through `.reload` %<what>s. A request " \
              "spec asserts the response and the authorization, plus at most one coarse " \
              "assertion that the request took effect. Keep one, and move attributes, " \
              "validations and edge cases to the model spec."

        EXAMPLE_METHODS = %i[it specify example scenario its].freeze

        # @!method value_expectation(node)
        def_node_matcher :value_expectation, <<~PATTERN
          (send (send nil? :expect $_) {:to :not_to :to_not} $_ ...)
        PATTERN

        # @!method have_attributes_keys(node)
        def_node_matcher :have_attributes_keys, <<~PATTERN
          (send nil? :have_attributes $hash)
        PATTERN

        def on_block(node)
          return unless example?(node)
          return if node.body.nil?

          reloads = reload_expectations(node.body)
          if reloads.size >= 2
            add_offense(node.send_node, message: format(MSG, what: "in #{reloads.size} expectations"))
          elsif reloads.size == 1 && attribute_count(reloads.first) > 1
            add_offense(node.send_node, message: format(MSG, what: "and checks several attributes at once"))
          end
        end
        alias on_numblock on_block
        alias on_itblock on_block

        private

        def example?(node)
          node.send_node.receiver.nil? && EXAMPLE_METHODS.include?(node.method_name)
        end

        # The matchers of `expect(subject).to matcher` whose subject calls
        # `.reload`.
        def reload_expectations(body)
          sends = body.each_descendant(:send).to_a
          sends.unshift(body) if body.send_type?

          sends.filter_map do |send|
            subject, matcher = value_expectation(send)
            matcher if subject && reloads?(subject)
          end
        end

        def reloads?(subject)
          [ subject, *subject.each_descendant(:send, :csend) ].any? do |node|
            node.call_type? && node.method?(:reload)
          end
        end

        def attribute_count(matcher)
          hash = have_attributes_keys(matcher)
          hash ? hash.pairs.size : 0
        end
      end
    end
  end
end

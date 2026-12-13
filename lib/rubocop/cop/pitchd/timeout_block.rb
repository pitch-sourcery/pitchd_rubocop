# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # `Timeout.timeout` raises into its block from another thread, at whatever
      # line the block happens to be on: inside a transaction, between a write
      # and its log, halfway through a connection checkout. Use the timeout
      # options of the client doing the slow thing.
      #
      # @example
      #   # bad
      #   Timeout.timeout(5) { http.get(url) }
      #
      #   # good
      #   Net::HTTP.start(host, open_timeout: 2, read_timeout: 5) { |http| http.get(path) }
      class TimeoutBlock < Base
        MSG = "Do not use `Timeout.timeout`; it can interrupt the block anywhere. Use the " \
              "client's own timeout options (`open_timeout`, `read_timeout`)."
        RESTRICT_ON_SEND = %i[timeout].freeze

        def_node_matcher :timeout_module?, "(const {nil? cbase} :Timeout)"

        def on_send(node)
          add_offense(node) if timeout_module?(node.receiver)
        end
      end
    end
  end
end

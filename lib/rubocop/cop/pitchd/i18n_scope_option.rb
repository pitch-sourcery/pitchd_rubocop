# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A translation key is written out in full, dotted, so searching the code
      # for a key from the locale file finds every place that uses it. A
      # `scope:` option splits the key in two. `Rails/DotSeparatedKeys` reports
      # only a literal key with a scope given as an array or a symbol, and
      # passes a dotted string, a constant or a variable. This cop reports every
      # `scope:` on `t`, `translate`, `I18n.t` and `I18n.translate`, so where
      # both apply both report; autocorrecting `Rails/DotSeparatedKeys` clears
      # those.
      #
      # @example
      #   # bad
      #   t("pending", scope: "admin.applications.status")
      #   I18n.t(:headers, scope: EXPORT_SCOPE)
      #
      #   # good
      #   t("admin.applications.status.pending")
      #   I18n.t("projects.questions_export.headers")
      class I18nScopeOption < Base
        MSG = "Write the whole dotted key (`t(\"admin.applications.status.pending\")`) instead of " \
              "passing `scope:`, so a search for the key finds this call."
        RESTRICT_ON_SEND = %i[t translate].freeze

        # @!method translation_receiver?(node)
        def_node_matcher :translation_receiver?, <<~PATTERN
          {nil? (const {nil? cbase} :I18n)}
        PATTERN

        def on_send(node)
          return unless translation_receiver?(node.receiver)

          options = node.last_argument
          return unless options&.hash_type?

          scope = options.pairs.find { |pair| pair.key.sym_type? && pair.key.value == :scope }
          add_offense(scope) if scope
        end
        alias on_csend on_send
      end
    end
  end
end

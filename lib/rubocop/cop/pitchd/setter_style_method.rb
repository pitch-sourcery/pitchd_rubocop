# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A model's public verbs name what happens in the domain, not which write
      # fires underneath. `set_status` and `update_flag` say nothing a caller
      # could not get from `update`; `close` and `publish` say what changed.
      #
      # Private methods and methods a callback macro names (`before_save
      # :set_slug`) are not verbs a caller uses, so they are not checked.
      #
      # @example
      #   # bad
      #   def set_status(status)
      #     update!(status: status)
      #   end
      #
      #   # good
      #   def close
      #     update!(status: :closed, closed_at: Time.current)
      #   end
      class SetterStyleMethod < Base
        include PublicMethods
        include CallbackMethods

        MSG = "`%<name>s` names the write, not the domain event. Name the verb " \
              "(`close`, `publish`, `archive`) that says what happens."
        PATTERN = /\A(?:set|update)_/

        def on_class(node)
          check(node)
        end

        def on_module(node)
          check(node)
        end

        private

        def check(node)
          callbacks = callback_method_names(node.body)

          public_defs(node.body).each do |method|
            next unless method.def_type? && PATTERN.match?(method.method_name.to_s)
            next if callbacks.include?(method.method_name)

            add_offense(method.loc.name, message: format(MSG, name: method.method_name))
          end
        end
      end
    end
  end
end

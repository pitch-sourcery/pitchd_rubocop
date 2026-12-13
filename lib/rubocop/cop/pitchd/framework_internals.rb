# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # Application code uses Rails through its public API. An internal (a
      # private method, an instance variable of another object, Arel, a raw
      # connection) has no contract: it changes in a minor release, and the
      # code that leaned on it breaks with no deprecation warning.
      #
      # Flags:
      # - `send`, `__send__`, or `public_send` with a literal name that starts
      #   with an underscore;
      # - `send` or `__send__` with a literal name on another object, which
      #   calls a private method from outside;
      # - `instance_variable_get`, `instance_variable_set`, and `instance_eval`
      #   on another object;
      # - a method matching `ForbiddenMethodPatterns` (`_save_callbacks`,
      #   `_reflections`, …);
      # - an `Arel::` constant and `arel_table` (`Arel.sql` is public API);
      # - a `ConnectionMethods` call on a connection, which bypasses the model.
      #
      # @example
      #   # bad
      #   article.send(:normalize_title)
      #   Article._save_callbacks
      #   Article.arel_table[:published_at].gt(1.day.ago)
      #   ActiveRecord::Base.connection.execute("UPDATE articles SET ...")
      #
      #   # good
      #   article.normalized_title
      #   Article.where(published_at: 1.day.ago..)
      class FrameworkInternals < Base
        MSG_UNDERSCORE = "Do not call `%<name>s`: a leading underscore marks a framework internal. Use the public API."
        MSG_PRIVATE = "Do not `%<method>s` a private method into another object. Give it a public " \
                      "method that says what the caller needs."
        MSG_IVAR = "Do not use `%<method>s` on another object. Read and change it through its public methods."
        MSG_PATTERN = "`%<name>s` is a framework internal. Use the public API it backs."
        MSG_AREL = "Do not build queries with Arel; it is private API. Use `where`, ranges, and " \
                   "named scopes (`Arel.sql` for a trusted SQL fragment is fine)."
        MSG_CONNECTION = "Do not run SQL through `connection.%<method>s` in application code. " \
                         "Query through the model, or move the statement to a migration."

        DYNAMIC_SENDS = %i[send __send__ public_send].freeze
        PRIVATE_SENDS = %i[send __send__].freeze
        IVAR_METHODS = %i[instance_variable_get instance_variable_set instance_eval].freeze
        CONNECTIONS = %i[connection lease_connection].freeze

        def on_send(node)
          if DYNAMIC_SENDS.include?(node.method_name)
            check_dynamic_send(node)
          elsif IVAR_METHODS.include?(node.method_name)
            check_ivar(node)
          elsif node.method?(:arel_table)
            add_offense(node, message: MSG_AREL)
          elsif connection?(node.receiver) && connection_methods.include?(node.method_name.to_s)
            add_offense(node, message: format(MSG_CONNECTION, method: node.method_name))
          elsif forbidden_pattern?(node.method_name)
            add_offense(node.loc.selector, message: format(MSG_PATTERN, name: node.method_name))
          end
        end
        alias on_csend on_send

        def on_const(node)
          return if node.parent&.const_type? # report the whole constant once
          return unless node.namespace&.const_type? && arel_root?(node)

          add_offense(node, message: MSG_AREL)
        end

        private

        def check_dynamic_send(node)
          name = node.first_argument
          return unless name&.sym_type? || name&.str_type?

          if name.value.to_s.start_with?("_")
            add_offense(node, message: format(MSG_UNDERSCORE, name: name.value))
          elsif PRIVATE_SENDS.include?(node.method_name) && other_object?(node.receiver)
            add_offense(node, message: format(MSG_PRIVATE, method: node.method_name))
          end
        end

        def check_ivar(node)
          return unless other_object?(node.receiver)

          add_offense(node, message: format(MSG_IVAR, method: node.method_name))
        end

        def other_object?(receiver)
          !receiver.nil? && !receiver.self_type?
        end

        def arel_root?(node)
          root = node
          root = root.namespace while root.namespace&.const_type?
          root.short_name == :Arel && (root.namespace.nil? || root.namespace.cbase_type?)
        end

        def connection?(receiver)
          receiver&.send_type? && CONNECTIONS.include?(receiver.method_name)
        end

        def forbidden_pattern?(name)
          forbidden_patterns.any? { |pattern| pattern.match?(name.to_s) }
        end

        def forbidden_patterns
          @forbidden_patterns ||= Array(cop_config["ForbiddenMethodPatterns"]).map { |pattern| Regexp.new(pattern) }
        end

        def connection_methods
          @connection_methods ||= Array(cop_config["ConnectionMethods"]).map(&:to_s)
        end
      end
    end
  end
end

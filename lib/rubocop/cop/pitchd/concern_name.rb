# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # Concerns share one constant namespace across the autoload roots, so a
      # concern's name says which layer it belongs to.
      #
      # - A model concern is an adjective of the verb it gives its includers:
      #   `Publishable`, `Taggable`.
      # - A controller concern is `{Parent}Scoped`, `Set{Detail}`, or a noun for
      #   the mechanism it adds: `BoardScoped`, `SetLocale`, `Authentication`.
      #   It is never an adjective (that shape is the model layer's).
      #
      # Neither layer uses a `Has` prefix, a bare gerund, or a `Concern`,
      # `Behavior`, `Module`, or `Helper` suffix.
      #
      # Only the module the file is named for is checked, so the `Card` around
      # `Card::Closeable` is not mistaken for the concern.
      #
      # @example
      #   # bad — app/models/concerns/publishing.rb
      #   module Publishing
      #
      #   # good
      #   module Publishable
      #
      #   # bad — app/controllers/concerns/searchable.rb
      #   module Searchable
      #
      #   # good
      #   module BoardScoped
      class ConcernName < Base
        MSG_MODEL = "Name a model concern for what its includers can do, as an `-able` " \
                    "adjective of the verb: `Publishable`, `Taggable`."
        MSG_CONTROLLER = "Name a controller concern `{Parent}Scoped`, `Set{Detail}`, or a noun " \
                         "for the mechanism (`Authentication`). An `-able` adjective is a model concern's shape."
        MSG_NEVER = "A concern is never named with a `Has` prefix, a bare gerund, or a " \
                    "`Concern`, `Behavior`, `Module`, or `Helper` suffix."

        ADJECTIVE = /(?:able|ible)\z/
        FORBIDDEN = /\AHas[A-Z]|ing\z|(?:Concern|Behavior|Behaviour|Module|Helper)\z/

        def on_module(node)
          name = node.identifier.short_name.to_s
          return unless defined_by_file?(name)

          message = message_for(name)
          add_offense(node.identifier, message: message) if message
        end

        private

        def message_for(name)
          return MSG_NEVER if FORBIDDEN.match?(name)

          if model_concern?
            MSG_MODEL unless ADJECTIVE.match?(name)
          elsif controller_concern?
            MSG_CONTROLLER if ADJECTIVE.match?(name)
          end
        end

        def defined_by_file?(name)
          File.basename(path, ".rb") == name.gsub(/([a-z\d])([A-Z])/, '\\1_\\2').downcase
        end

        def model_concern?
          path.include?("app/models/concerns/")
        end

        def controller_concern?
          path.include?("app/controllers/concerns/")
        end

        def path
          processed_source.file_path.to_s
        end
      end
    end
  end
end

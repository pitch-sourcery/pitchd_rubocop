# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A method's name says everything it does. `handle`, `process`, or
      # `data` alone say only that something happens or something is returned;
      # name the object too (`process_refund`, `billing_details`).
      #
      # Only a name that is nothing but one of `VagueNames` is flagged.
      # `perform` is the contract of a job, and the REST actions of a
      # controller (`update`) are the contract of a controller, so those are
      # allowed where they are the contract, a controller concern included.
      #
      # @example
      #   # bad
      #   def process
      #     charges.each(&:refund)
      #   end
      #
      #   # good
      #   def refund_charges
      #     charges.each(&:refund)
      #   end
      class VagueMethodName < Base
        MSG = "`%<name>s` alone does not say what the method does or returns. Name what it " \
              "acts on or returns too (`refund_charges`, `billing_details`)."
        REST_ACTIONS = %i[index show new create edit update destroy].freeze

        def on_def(node)
          name = node.method_name
          return unless vague_names.include?(name.to_s)
          return if contract?(node, name)

          add_offense(node.loc.name, message: format(MSG, name: name))
        end
        alias on_defs on_def

        private

        def contract?(node, name)
          return true if REST_ACTIONS.include?(name) && controller?(node)

          klass = node.each_ancestor(:class).first
          name == :perform && !klass.nil? && job?(klass)
        end

        # A controller, or a controller concern that supplies its actions.
        def controller?(node)
          return true if processed_source.file_path.to_s.include?("app/controllers/")

          node.each_ancestor(:class).any? { |klass| klass.identifier.short_name.to_s.end_with?("Controller") }
        end

        def job?(klass)
          parent = klass.parent_class
          return false unless parent&.const_type?

          parent.const_name == "ActiveJob::Base" || parent.short_name.to_s.end_with?("Job")
        end

        def vague_names
          @vague_names ||= Array(cop_config["VagueNames"]).map(&:to_s)
        end
      end
    end
  end
end

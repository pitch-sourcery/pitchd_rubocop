# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A concern holds only what is true for every class that includes it. A
      # concern that asks who included it (`is_a?(Article)`,
      # `self.class.name == "Card"`, `respond_to?(:board)`) holds something
      # that is true for some of them; that part belongs on those includers.
      #
      # Only questions about `self` are flagged. Asking an argument what it is
      # is not branching on the includer.
      #
      # @example
      #   # bad
      #   module Publishable
      #     extend ActiveSupport::Concern
      #
      #     def publish
      #       notify_board if is_a?(Card)
      #       update!(published_at: Time.current)
      #     end
      #   end
      #
      #   # good — the includer that needs more says so
      #   class Card < ApplicationRecord
      #     include Publishable
      #
      #     def publish
      #       super
      #       notify_board
      #     end
      #   end
      class ConcernBranchesOnIncluder < Base
        MSG = "This concern branches on which class includes it (`%<source>s`). Keep only " \
              "what is true for every includer; move the rest to the includers that need it."
        TYPE_CHECKS = %i[is_a? kind_of? instance_of?].freeze
        CLASS_COMPARISONS = %i[== != < <= ===].freeze
        NAME_COMPARISONS = %i[== != === eql? in? include? start_with? end_with? match? =~].freeze

        def_node_matcher :self_class?, "(send {nil? self} :class)"
        def_node_matcher :extends_concern?, "(send nil? :extend (const (const {nil? cbase} :ActiveSupport) :Concern))"

        def on_send(node)
          return unless in_concern?(node)
          return unless includer_check?(node)

          add_offense(node, message: format(MSG, source: node.source))
        end

        def on_case(node)
          subject = node.condition
          return unless subject && (subject.self_type? || self_class?(subject))
          return unless in_concern?(node)

          add_offense(node.loc.keyword.join(subject.source_range), message: format(MSG, source: "case #{subject.source}"))
        end

        private

        def includer_check?(node)
          on_self = node.receiver.nil? || node.receiver.self_type?

          if TYPE_CHECKS.include?(node.method_name)
            on_self
          elsif node.method?(:respond_to?)
            on_self && node.first_argument&.sym_type?
          elsif node.method?(:name)
            self_class?(node.receiver) && compared?(node)
          else
            CLASS_COMPARISONS.include?(node.method_name) && self_class?(node.receiver)
          end
        end

        # `self.class.name` in a message or a log line is not a branch.
        def compared?(node)
          parent = node.parent
          return false if parent.nil?
          return true if parent.when_type? || (parent.case_type? && parent.condition.equal?(node))

          parent.send_type? && NAME_COMPARISONS.include?(parent.method_name)
        end

        def in_concern?(node)
          return true if concern_path?

          node.each_ancestor(:module).any? do |mod|
            mod.body && (extends_concern?(mod.body) || mod.body.each_child_node(:send).any? { |send| extends_concern?(send) })
          end
        end

        def concern_path?
          path = processed_source.file_path.to_s
          path.include?("/concerns/")
        end
      end
    end
  end
end

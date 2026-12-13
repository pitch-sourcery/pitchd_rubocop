# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # Pass a job the id, not the record. The record can change or be deleted
      # before the job runs, so the job must read it again in `perform`.
      #
      # The cop flags only what it can see is a record: `self`, an instance
      # variable, and a local assigned from a finder earlier in the same method.
      # A mailer's `with(record: …)` is a different case and is not checked.
      #
      # @example
      #   # bad
      #   NotifySubscribersJob.perform_later(self)
      #   NotifySubscribersJob.perform_later(@article)
      #
      #   article = Article.find(params[:id])
      #   NotifySubscribersJob.perform_later(article)
      #
      #   # good
      #   NotifySubscribersJob.perform_later(id)
      #   NotifySubscribersJob.perform_later(@article.id)
      class JobRecordArgument < Base
        MSG = "Pass `%<source>s.id`, not the record: it can change or be deleted before the " \
              "job runs, and the job must read it again in `perform`."
        RESTRICT_ON_SEND = %i[perform_later].freeze
        FINDERS = %i[find find_by find_by! find_sole_by sole first first! last last! take take!].freeze

        def on_send(node)
          values(node.arguments).each do |argument|
            next unless record?(argument, node)

            add_offense(argument, message: format(MSG, source: argument.source))
          end
        end

        private

        # Positional arguments, and the values of a trailing keyword hash.
        def values(arguments)
          arguments.flat_map do |argument|
            argument.hash_type? ? argument.pairs.map(&:value) : [ argument ]
          end
        end

        def record?(argument, call)
          return true if argument.self_type? || argument.ivar_type?

          argument.lvar_type? && assigned_from_finder?(argument.children.first, call)
        end

        def assigned_from_finder?(name, call)
          method = call.each_ancestor(:def, :defs).first
          return false if method.nil?

          method.each_descendant(:lvasgn).any? do |assignment|
            assignment.children.first == name && finder?(assignment.children.last) &&
              assignment.source_range.end_pos < call.source_range.begin_pos
          end
        end

        def finder?(value)
          value&.send_type? && !value.receiver.nil? && FINDERS.include?(value.method_name)
        end
      end
    end
  end
end

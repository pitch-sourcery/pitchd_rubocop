# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # What is still to do belongs in a task list or an issue, where someone
      # will see it. A `# TODO` in shipped code is read only by whoever next
      # opens the file, and it outlives the reason it was written.
      #
      # @example
      #   # bad
      #   # TODO: handle archived boards
      #   def visible_boards
      #
      #   # good — fix it, or file it as a task or issue, and leave no comment
      class TodoComment < Base
        MSG = "Do not leave `%<keyword>s` comments. Fix it now, or file it as a task or issue."

        def on_new_investigation
          processed_source.comments.each do |comment|
            keyword = keyword_in(comment.text)
            add_offense(comment, message: format(MSG, keyword: keyword)) if keyword
          end
        end

        private

        def keyword_in(text)
          match = text.match(/\A#+\s*(\w+)\b/)
          return unless match

          keywords.find { |keyword| keyword.casecmp?(match[1]) }
        end

        def keywords
          Array(cop_config["Keywords"])
        end
      end
    end
  end
end

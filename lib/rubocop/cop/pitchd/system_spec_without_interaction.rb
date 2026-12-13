# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A system spec earns its browser by interacting: filling in, clicking,
      # choosing. An example that visits a page and only asserts is a request
      # spec running slowly; move it to spec/requests/ and assert on
      # `response.body`.
      #
      # A helper defined in the same file counts when its body interacts. One
      # defined elsewhere (`spec/support/`) is invisible to the cop: add its
      # name to `InteractionMethods`.
      #
      # @example
      #   # bad
      #   it "shows the article" do
      #     visit article_path(article)
      #     expect(page).to have_content(article.title)
      #   end
      #
      #   # good — spec/requests/articles_spec.rb
      #   it "shows the article" do
      #     get article_path(article)
      #     expect(response.body).to include(article.title)
      #   end
      class SystemSpecWithoutInteraction < Base
        MSG = "This example visits and only asserts. Without an interaction (`fill_in`, " \
              "`click_*`, `select`, `check`, `attach_file`) it belongs in a request spec."
        EXAMPLES = %i[it specify example scenario its].freeze

        def on_block(node)
          return unless example?(node)

          calls = node.each_descendant(:send).map(&:method_name)
          return unless calls.include?(:visit)
          return if calls.any? { |name| interaction?(name) }

          add_offense(node.send_node)
        end
        alias on_numblock on_block
        alias on_itblock on_block

        private

        def example?(node)
          node.send_node.receiver.nil? && EXAMPLES.include?(node.method_name)
        end

        def interaction?(name)
          name.to_s.start_with?("click_") || interaction_methods.include?(name.to_s) ||
            local_helpers.include?(name)
        end

        # Methods defined in this file that interact, directly or through
        # another such method.
        def local_helpers
          @local_helpers ||= begin
            defs = processed_source.ast&.each_node(:def).to_a
            found = []
            loop do
              added = defs.reject { |defn| found.include?(defn.method_name) }.select do |defn|
                defn.each_descendant(:send).any? do |send|
                  found.include?(send.method_name) || send.method_name.to_s.start_with?("click_") ||
                    interaction_methods.include?(send.method_name.to_s)
                end
              end
              break found if added.empty?

              found.concat(added.map(&:method_name))
            end
          end
        end

        def interaction_methods
          @interaction_methods ||= Array(cop_config["InteractionMethods"]).map(&:to_s)
        end
      end
    end
  end
end

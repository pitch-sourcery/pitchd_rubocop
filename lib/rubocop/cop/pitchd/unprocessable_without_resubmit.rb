# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A 422 is not a working page. `have_http_status(:unprocessable_content)`
      # passes for a re-rendered form the user could never resubmit: one
      # addressed to a verb the route does not serve, or one that lost the
      # record's id. What a failure path owns is the recovery, so the example
      # submits the invalid input, then the corrected input, and asserts that
      # the second request succeeds.
      #
      # The cop counts the requests (`RequestMethods`) written in the example's
      # own body, including inside `expect { }`, and in helper methods defined
      # in the same file that the body calls. It reports an example that
      # asserts a 422 after exactly one. A request made in a `before` block or
      # in a helper defined elsewhere is invisible to it, so an example with no
      # request in its body is left alone, and so is one whose only request
      # sits inside an iterator, which may run more than once.
      #
      # @example
      #   # bad
      #   it "rejects a blank title" do
      #     post articles_path, params: { article: { title: "" } }
      #
      #     expect(response).to have_http_status(:unprocessable_content)
      #   end
      #
      #   # good
      #   it "rejects a blank title, then accepts the corrected one" do
      #     post articles_path, params: { article: { title: "" } }
      #
      #     expect(response).to have_http_status(:unprocessable_content)
      #
      #     post articles_path, params: { article: { title: "Second attempt" } }
      #
      #     expect(response).to redirect_to(article_path(Article.last))
      #   end
      class UnprocessableWithoutResubmit < Base
        MSG = "This example asserts a 422 after a single request. A 422 also passes for a " \
              "re-rendered form the user could never resubmit (a verb the route does not serve, " \
              "a lost record id). Send the corrected input as a second request and assert that " \
              "it succeeds."

        EXAMPLE_METHODS = %i[it specify example scenario its].freeze
        UNPROCESSABLE_SYMBOLS = Set[:unprocessable_content, :unprocessable_entity].freeze

        # @!method unprocessable_status?(node)
        def_node_matcher :unprocessable_status?, <<~PATTERN
          (send nil? :have_http_status {(sym %UNPROCESSABLE_SYMBOLS) (int 422)})
        PATTERN

        def on_block(node)
          return unless example?(node)
          return if node.body.nil?

          assertion = sends_in(node.body).find { |send| unprocessable_status?(send) }
          return if assertion.nil?

          requests = requests_in(node.body)
          return unless requests.size == 1
          return if inside_iterator?(requests.first, node)

          add_offense(assertion)
        end
        alias on_numblock on_block
        alias on_itblock on_block

        private

        def example?(node)
          node.send_node.receiver.nil? && EXAMPLE_METHODS.include?(node.method_name)
        end

        def sends_in(body)
          sends = body.each_descendant(:send).to_a
          sends.unshift(body) if body.send_type?
          sends
        end

        # Each request in the body, and each made by a same-file helper the body
        # calls, counted once per call.
        def requests_in(body)
          sends_in(body).flat_map do |send|
            next [] unless send.receiver.nil?
            next [ send ] if request_methods.include?(send.method_name)

            Array.new(helper_requests.fetch(send.method_name, 0), send)
          end
        end

        # Requests each helper defined in this file makes, its own and those of
        # the same-file helpers it calls. A helper that calls itself counts as
        # making two, which is enough to leave the example alone.
        def helper_requests
          @helper_requests ||= begin
            defs = processed_source.ast&.each_node(:def).to_a.group_by(&:method_name)
            counts = {}
            resolve = lambda do |name, seen|
              next counts[name] if counts.key?(name)
              next 2 if seen.include?(name)

              total = defs.fetch(name).sum do |defn|
                defn.each_descendant(:send).sum do |send|
                  next 0 unless send.receiver.nil?
                  next 1 if request_methods.include?(send.method_name)

                  defs.key?(send.method_name) ? resolve.call(send.method_name, seen + [ name ]) : 0
                end
              end
              counts[name] = total
            end
            defs.each_key { |name| resolve.call(name, []) }
            counts
          end
        end

        # A request inside any block but `expect { }` may run more than once.
        def inside_iterator?(request, example)
          request.each_ancestor(:block, :numblock, :itblock).take_while { |ancestor| !ancestor.equal?(example) }
                 .any? { |block| !(block.send_node.receiver.nil? && block.method?(:expect)) }
        end

        def request_methods
          @request_methods ||= Array(cop_config["RequestMethods"]).map(&:to_sym)
        end
      end
    end
  end
end

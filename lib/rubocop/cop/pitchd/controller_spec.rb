# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # Controller specs are deprecated; request specs replace them. A
      # controller spec calls the action without routing, middleware, or a
      # rendered response, so it passes for a request the app would refuse.
      #
      # @example
      #   # bad — spec/controllers/articles_controller_spec.rb
      #   RSpec.describe ArticlesController, type: :controller do
      #     it "creates an article" do
      #       post :create, params: { article: { title: "Hello" } }
      #     end
      #   end
      #
      #   # good — spec/requests/articles_spec.rb
      #   it "creates an article" do
      #     post articles_path, params: { article: { title: "Hello" } }
      #   end
      class ControllerSpec < Base
        MSG_TYPE = "Controller specs are not written. Test the action through a request spec, " \
                   "which goes through routing and middleware."
        MSG_PATH = "spec/controllers/ holds controller specs, which are not written. Move these " \
                   "to spec/requests/ and drive the action by its path."

        def_node_matcher :controller_type?, "(pair (sym :type) (sym :controller))"

        def on_new_investigation
          return unless processed_source.file_path.to_s.include?("spec/controllers/")
          return if processed_source.blank?

          add_offense(processed_source.buffer.line_range(1), message: MSG_PATH)
        end

        def on_pair(node)
          add_offense(node, message: MSG_TYPE) if controller_type?(node)
        end
      end
    end
  end
end

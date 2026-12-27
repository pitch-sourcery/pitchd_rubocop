# frozen_string_literal: true

module Admin
  class ArticlePolicy < ApplicationPolicy
    def show?
      true
    end
  end
end

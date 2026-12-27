# frozen_string_literal: true

module Admin
  class CardPolicy < ApplicationPolicy
    def show?
      true
    end
  end
end

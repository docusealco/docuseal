# frozen_string_literal: true

class AddUsersCreatedAtIndex < ActiveRecord::Migration[8.1]
  def change
    add_index :users, :created_at, if_not_exists: true
  end
end

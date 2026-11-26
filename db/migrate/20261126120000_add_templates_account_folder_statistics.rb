# frozen_string_literal: true

class AddTemplatesAccountFolderStatistics < ActiveRecord::Migration[8.1]
  def up
    return unless adapter_name == 'PostgreSQL'

    execute <<~SQL.squish
      CREATE STATISTICS IF NOT EXISTS templates_account_folder_stats (dependencies, ndistinct)
      ON account_id, folder_id FROM templates
    SQL
  end

  def down
    return unless adapter_name == 'PostgreSQL'

    execute 'DROP STATISTICS IF EXISTS templates_account_folder_stats'
  end
end

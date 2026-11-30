# frozen_string_literal: true

# Shares its version with the column the personal fork added before the gem
# owned feed_type, so databases that already ran that migration skip this one.
class AddFeedTypeToCustomFeedConfigs < ActiveRecord::Migration[7.2]
  def change
    return if column_exists?(:custom_feed_configs, :feed_type)

    add_column :custom_feed_configs, :feed_type, :string, null: false, default: 'standard'
  end
end

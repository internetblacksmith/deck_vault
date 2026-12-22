# frozen_string_literal: true

# Where a related set comes among the sets that share its parent's binder.
# Empty until the order is changed: such sets follow in the order they were
# downloaded, which is the order binders had before this column.
class AddBinderPositionToCardSets < ActiveRecord::Migration[8.1]
  def change
    add_column :card_sets, :binder_position, :integer
  end
end

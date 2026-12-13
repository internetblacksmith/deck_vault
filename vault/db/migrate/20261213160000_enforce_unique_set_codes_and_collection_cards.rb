# frozen_string_literal: true

# The models validate that a set code and a collection entry's card are
# unique, but two requests or jobs at the same moment can both pass that
# check. Unique indexes make the database refuse the second row.
class EnforceUniqueSetCodesAndCollectionCards < ActiveRecord::Migration[8.1]
  def up
    refuse_duplicates("card_sets", "code")
    refuse_duplicates("collection_cards", "card_id")

    add_index :card_sets, :code, unique: true
    remove_index :collection_cards, :card_id
    add_index :collection_cards, :card_id, unique: true
  end

  def down
    remove_index :collection_cards, :card_id
    add_index :collection_cards, :card_id
    remove_index :card_sets, :code
  end

  private

  def refuse_duplicates(table, column)
    duplicates = select_values("SELECT #{column} FROM #{table} GROUP BY #{column} HAVING COUNT(*) > 1")
    return if duplicates.empty?

    raise ActiveRecord::MigrationError,
      "#{table} has more than one row for #{column}: #{duplicates.first(10).join(', ')}. " \
      "Remove the extra rows, then migrate again. Nothing was changed."
  end
end

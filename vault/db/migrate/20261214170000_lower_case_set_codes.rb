# frozen_string_literal: true

# Set codes are stored in lower case, as Scryfall writes them. A set that was
# downloaded with its code typed in capitals is renamed. Two sets whose codes
# differ only in case cannot both be kept: the migration names them and
# changes nothing, so one of them can be deleted first.
class LowerCaseSetCodes < ActiveRecord::Migration[8.1]
  def up
    clashes = select_values("SELECT LOWER(code) FROM card_sets GROUP BY LOWER(code) HAVING COUNT(*) > 1")
    if clashes.any?
      raise ActiveRecord::MigrationError,
            "These set codes exist more than once, differing only in capitals: #{clashes.join(', ')}. " \
            "Delete the copy you do not want, then run the migration again."
    end

    execute("UPDATE card_sets SET code = LOWER(code) WHERE code <> LOWER(code)")
    execute("UPDATE card_sets SET parent_set_code = LOWER(parent_set_code) WHERE parent_set_code <> LOWER(parent_set_code)")
  end

  def down
    # The capitals a code was typed with are not kept, and nothing reads them
  end
end

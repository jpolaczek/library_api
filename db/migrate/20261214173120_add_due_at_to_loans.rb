class AddDueAtToLoans < ActiveRecord::Migration[8.1]
  def change
    # In three steps, so it also works on a table that already has loans:
    # add the column, give existing loans the standard 30-day term, then
    # make it required.
    add_column :loans, :due_at, :datetime
    up_only { execute "UPDATE loans SET due_at = borrowed_at + interval '30 days'" }
    change_column_null :loans, :due_at, false
  end
end

class CreateBooks < ActiveRecord::Migration[8.1]
  def change
    create_table :books do |t|
      t.string :serial_number, null: false, index: { unique: true }
      t.string :title, null: false
      t.string :author, null: false
      # Soft delete: NULL while the book is in the catalogue.
      t.datetime :deleted_at

      t.timestamps

      # Six digits, stored as a string to keep leading zeros (e.g. "004521").
      t.check_constraint "serial_number ~ '^[0-9]{6}$'", name: "books_serial_number_format"
    end
  end
end

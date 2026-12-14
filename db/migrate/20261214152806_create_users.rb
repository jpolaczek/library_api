class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :card_number, null: false, index: { unique: true }
      t.string :name, null: false
      # Stored lowercased by the model, so a plain unique index is enough
      # to make addresses unique regardless of case.
      t.string :email, null: false, index: { unique: true }

      t.timestamps

      # Six digits, stored as a string to keep leading zeros (e.g. "000123").
      t.check_constraint "card_number ~ '^[0-9]{6}$'", name: "users_card_number_format"
    end
  end
end

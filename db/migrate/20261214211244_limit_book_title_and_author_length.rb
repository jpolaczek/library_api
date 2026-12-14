class LimitBookTitleAndAuthorLength < ActiveRecord::Migration[8.1]
  # varchar(255): the database refuses a longer title or author too.
  # change_column cannot be reversed on its own, hence up and down.
  def up
    change_column :books, :title, :string, limit: 255
    change_column :books, :author, :string, limit: 255
  end

  def down
    change_column :books, :title, :string
    change_column :books, :author, :string
  end
end

class CreateLoans < ActiveRecord::Migration[8.1]
  def change
    create_table :loans do |t|
      t.references :book, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.datetime :borrowed_at, null: false
      # NULL while the book is out. A returned loan stays as history.
      t.datetime :returned_at

      t.timestamps

      # A book can be borrowed by only one user at a time: at most one
      # not-returned loan per book. Returned ones are not limited.
      t.index :book_id, unique: true, where: "returned_at IS NULL",
                        name: "index_loans_on_book_id_not_returned"
      t.check_constraint "returned_at IS NULL OR returned_at >= borrowed_at",
                         name: "loans_returned_after_borrowed"
    end
  end
end

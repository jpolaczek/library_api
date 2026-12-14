class BooksController < ApplicationController
  def index
    # Preloads current loans and their users: three queries for any number of books.
    books = Book.not_deleted.includes(current_loan: :user).order(:serial_number)

    render json: books.map { |book| book_json(book) }
  end

  def destroy
    Book.not_deleted.find_by!(serial_number: params[:serial_number]).soft_delete!
    head :no_content
  end

  private

  def book_json(book)
    loan = book.current_loan

    {
      serial_number: book.serial_number,
      title: book.title,
      author: book.author,
      status: loan ? "borrowed" : "available",
      current_loan: loan && {
        borrowed_at: loan.borrowed_at,
        user: { card_number: loan.user.card_number, name: loan.user.name }
      }
    }
  end
end

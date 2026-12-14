class BooksController < ApplicationController
  def index
    # Preloads current loans and their users: three queries for any number of books.
    books = Book.not_deleted.includes(current_loan: :user).order(:serial_number)

    render json: books.map { |book| book_json(book) }
  end

  def show
    book = find_book(params[:serial_number])
    # Latest first; users preloaded, so the history length does not add queries.
    loans = book.loans.includes(:user).order(borrowed_at: :desc)

    render json: book_json(book).merge(loans: loans.map { |loan| loan_json(loan) })
  end

  def destroy
    find_book(params[:serial_number]).soft_delete!
    head :no_content
  end

  private

  def find_book(serial_number)
    Book.not_deleted.find_by!(serial_number:)
  end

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

  # A history entry, with the full reader's data the task asks for.
  def loan_json(loan)
    {
      borrowed_at: loan.borrowed_at,
      returned_at: loan.returned_at,
      user: { card_number: loan.user.card_number, name: loan.user.name, email: loan.user.email }
    }
  end
end

class BooksController < ApplicationController
  include Pagination

  # The book's loan state does not allow the operation, e.g. it is already borrowed.
  rescue_from Book::Conflict do |error|
    render json: { error: error.message }, status: :conflict
  end

  def index
    # Preloads current loans and their users: four queries for any page size,
    # with the count.
    books, pagination = paginate(
      Book.not_deleted.includes(current_loan: :user).order(:serial_number),
      page: params[:page], per_page: params[:per_page]
    )

    render json: { books: books.map { |book| book_json(book) }, pagination: }
  end

  def show
    book = find_book(params[:serial_number])
    # Latest first; id breaks ties, so pages never repeat or skip a loan. Users
    # preloaded, so the page size does not add queries.
    loans, pagination = paginate(
      book.loans.includes(:user).order(borrowed_at: :desc, id: :desc),
      page: params[:page], per_page: params[:per_page]
    )

    render json: book_json(book).merge(loans: loans.map { |loan| loan_json(loan) }, pagination:)
  end

  def create
    # permit: only these attributes, each as a single value; anything else is ignored.
    book = Book.new(params.permit(:serial_number, :title, :author))

    if save_book(book)
      render json: book_json(book), status: :created
    else
      render json: { errors: book.errors }, status: :unprocessable_content
    end
  end

  def destroy
    find_book(params[:serial_number]).soft_delete!
    head :no_content
  end

  def borrow
    # The book is looked up before the user (receiver before arguments), so an
    # unknown book is a 404 even without a card number. expect: present and a
    # single value (not a hash or array), otherwise 400.
    loan = find_book(params[:serial_number]).borrow!(by: find_user(params.expect(:card_number)))

    render json: loan_json(loan), status: :created
  end

  def return_book
    loan = find_book(params[:serial_number]).return_book!

    render json: loan_json(loan)
  end

  private

  def find_book(serial_number)
    Book.not_deleted.find_by!(serial_number:)
  end

  def find_user(card_number)
    User.find_by!(card_number:)
  end

  # Like book.save, with one more case of a taken serial number: a concurrent
  # request inserted it after this book's uniqueness validation had passed,
  # and the unique index refused the insert. serial_number is the only unique
  # column of books, so the error can only be about it.
  def save_book(book)
    book.save
  rescue ActiveRecord::RecordNotUnique
    book.errors.add(:serial_number, :taken)
    false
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
        due_at: loan.due_at,
        user: { card_number: loan.user.card_number, name: loan.user.name }
      }
    }
  end

  # A loan with the full reader's data: history entries and borrow/return responses.
  def loan_json(loan)
    {
      borrowed_at: loan.borrowed_at,
      due_at: loan.due_at,
      returned_at: loan.returned_at,
      user: { card_number: loan.user.card_number, name: loan.user.name, email: loan.user.email }
    }
  end
end

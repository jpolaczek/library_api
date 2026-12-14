require "rails_helper"

RSpec.describe "Books", type: :request do
  describe "GET /books" do
    subject(:list_books) { get "/books" }

    let!(:book) { create(:book, serial_number: "004521", title: "Solaris", author: "Stanisław Lem", deleted_at:) }
    let(:deleted_at) { nil }

    context "when the book is available" do
      it "lists it as available", :aggregate_failures do
        list_books

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          [
            {
              "serial_number" => "004521", "title" => "Solaris", "author" => "Stanisław Lem",
              "status" => "available", "current_loan" => nil
            }
          ]
        )
      end
    end

    context "when the book is out" do
      let!(:loan) { create(:loan, book:, user:, borrowed_at: Time.utc(2026, 12, 1, 10, 0), returned_at:) }
      let(:user) { create(:user, card_number: "000123", name: "Anna Kowalska") }
      let(:returned_at) { nil }

      it "lists it as borrowed, with when and by whom", :aggregate_failures do
        list_books

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          [
            {
              "serial_number" => "004521", "title" => "Solaris", "author" => "Stanisław Lem",
              "status" => "borrowed",
              "current_loan" => {
                "borrowed_at" => "2026-12-01T10:00:00.000Z", "due_at" => "2026-12-31T10:00:00.000Z",
                "user" => { "card_number" => "000123", "name" => "Anna Kowalska" }
              }
            }
          ]
        )
      end

      context "and then returned" do
        let(:returned_at) { Time.utc(2026, 12, 5, 10, 0) }

        it "lists it as available again" do
          list_books

          expect(response.parsed_body).to contain_exactly(
            a_hash_including("serial_number" => "004521", "status" => "available", "current_loan" => nil)
          )
        end
      end

      context "along with more borrowed books" do
        let!(:more_loans) { create_list(:loan, 3) }

        it "loads them all in three queries: books, loans and users" do
          expect(count_queries { list_books }).to eq(3)
        end
      end
    end

    context "when the book is deleted" do
      let(:deleted_at) { 1.day.ago }

      it "leaves it out" do
        list_books

        expect(response.parsed_body).to eq([])
      end
    end

    context "with a book whose serial number comes earlier" do
      let!(:other_book) { create(:book, serial_number: "000042") }

      it "orders the books by serial number" do
        list_books

        expect(response.parsed_body.pluck("serial_number")).to eq(%w[000042 004521])
      end
    end
  end

  describe "GET /books/:serial_number" do
    subject(:show_book) { get "/books/#{requested_serial_number}" }

    let!(:book) { create(:book, serial_number:, title: "Solaris", author: "Stanisław Lem", deleted_at:) }
    let(:serial_number) { "004521" }
    let(:deleted_at) { nil }
    let(:requested_serial_number) { serial_number }

    context "when the book has never been borrowed" do
      let!(:another_books_loan) { create(:loan) }

      it "shows it as available, with an empty history", :aggregate_failures do
        show_book

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "serial_number" => "004521", "title" => "Solaris", "author" => "Stanisław Lem",
          "status" => "available", "current_loan" => nil, "loans" => []
        )
      end
    end

    context "when the book has been borrowed twice" do
      let(:anna) { create(:user, card_number: "000123", name: "Anna Kowalska", email: "anna@example.com") }
      let(:jan) { create(:user, card_number: "000456", name: "Jan Nowak", email: "jan@example.com") }
      let!(:first_loan) do
        create(:loan, book:, user: anna, borrowed_at: Time.utc(2026, 10, 1, 10), returned_at: Time.utc(2026, 10, 20, 10))
      end
      let!(:second_loan) do
        create(:loan, book:, user: jan, borrowed_at: Time.utc(2026, 11, 2, 10), returned_at: second_loan_returned_at)
      end
      let(:second_loan_returned_at) { nil }

      it "shows it as borrowed, with the whole history, latest first", :aggregate_failures do
        show_book

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "serial_number" => "004521", "title" => "Solaris", "author" => "Stanisław Lem",
          "status" => "borrowed",
          "current_loan" => {
            "borrowed_at" => "2026-11-02T10:00:00.000Z", "due_at" => "2026-12-02T10:00:00.000Z",
            "user" => { "card_number" => "000456", "name" => "Jan Nowak" }
          },
          "loans" => [
            {
              "borrowed_at" => "2026-11-02T10:00:00.000Z", "due_at" => "2026-12-02T10:00:00.000Z",
              "returned_at" => nil,
              "user" => { "card_number" => "000456", "name" => "Jan Nowak", "email" => "jan@example.com" }
            },
            {
              "borrowed_at" => "2026-10-01T10:00:00.000Z", "due_at" => "2026-10-31T10:00:00.000Z",
              "returned_at" => "2026-10-20T10:00:00.000Z",
              "user" => { "card_number" => "000123", "name" => "Anna Kowalska", "email" => "anna@example.com" }
            }
          ]
        )
      end

      context "and both loans have been returned" do
        let(:second_loan_returned_at) { Time.utc(2026, 11, 30, 10) }

        it "shows it as available, with the history kept", :aggregate_failures do
          show_book

          expect(response.parsed_body).to include("status" => "available", "current_loan" => nil)
          expect(response.parsed_body["loans"].pluck("returned_at"))
            .to eq(["2026-11-30T10:00:00.000Z", "2026-10-20T10:00:00.000Z"])
        end
      end

      context "and many more times before" do
        let!(:older_loans) do
          create_list(:loan, 3, book:, borrowed_at: Time.utc(2026, 9, 1, 10), returned_at: Time.utc(2026, 9, 5, 10))
        end

        it "loads it in five queries: the book, its current loan and that user, all loans and their users" do
          expect(count_queries { show_book }).to eq(5)
        end
      end
    end

    context "with an unknown serial number" do
      let(:requested_serial_number) { "999999" }

      it "responds with 404", :aggregate_failures do
        show_book

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "Book not found")
      end
    end

    context "when the book is deleted" do
      let(:deleted_at) { 1.day.ago }

      it "responds with 404", :aggregate_failures do
        show_book

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "Book not found")
      end
    end
  end

  describe "POST /books" do
    subject(:add_book) { post "/books", params: payload, as: :json }

    let(:payload) { { serial_number:, title:, author: } }
    let(:serial_number) { "004521" }
    let(:title) { "Solaris" }
    let(:author) { "Stanisław Lem" }

    it "adds the book to the catalogue as available and responds with 201", :aggregate_failures do
      add_book

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to eq(
        "serial_number" => "004521", "title" => "Solaris", "author" => "Stanisław Lem",
        "status" => "available", "current_loan" => nil
      )
      expect(Book.not_deleted.find_by(serial_number: "004521"))
        .to have_attributes(title: "Solaris", author: "Stanisław Lem")
    end

    context "with invalid attributes" do
      let(:serial_number) { "12345" }
      let(:title) { " " }

      it "responds with 422 and the errors of each attribute, adding nothing", :aggregate_failures do
        add_book

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body).to eq(
          "errors" => { "serial_number" => ["must be exactly 6 digits"], "title" => ["can't be blank"] }
        )
        expect(Book.count).to eq(0)
      end
    end

    context "with an empty body" do
      let(:payload) { {} }

      it "responds with 422 and every missing attribute", :aggregate_failures do
        add_book

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body).to eq(
          "errors" => {
            "serial_number" => ["can't be blank"], "title" => ["can't be blank"], "author" => ["can't be blank"]
          }
        )
      end
    end

    context "with an attribute the client may not set" do
      let(:payload) { { serial_number:, title:, author:, deleted_at: 1.day.ago } }

      it "ignores it", :aggregate_failures do
        add_book

        expect(response).to have_http_status(:created)
        expect(Book.find_by(serial_number:).deleted_at).to be_nil
      end
    end

    context "with an attribute given as an array instead of a single value" do
      let(:title) { ["Solaris"] }

      it "treats it as missing and responds with 422", :aggregate_failures do
        add_book

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body).to eq("errors" => { "title" => ["can't be blank"] })
      end
    end

    context "with the serial number of another book" do
      let!(:other_book) { create(:book, serial_number:, deleted_at: other_book_deleted_at) }
      let(:other_book_deleted_at) { nil }

      it "responds with 422", :aggregate_failures do
        add_book

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body).to eq("errors" => { "serial_number" => ["has already been taken"] })
      end

      context "even when that book is deleted, as serial numbers are never reused" do
        let(:other_book_deleted_at) { 1.day.ago }

        it "responds with 422", :aggregate_failures do
          add_book

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.parsed_body).to eq("errors" => { "serial_number" => ["has already been taken"] })
        end
      end

      context "when another request adds it at the same moment" do
        # The race: the uniqueness validation runs before the other request's
        # insert, so it sees no conflict, and the unique index decides.
        before { allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each) }

        it "responds with 422, like a number taken before", :aggregate_failures do
          add_book

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.parsed_body).to eq("errors" => { "serial_number" => ["has already been taken"] })
        end
      end
    end
  end

  describe "POST /books/:serial_number/borrow" do
    subject(:borrow_book) { post "/books/#{requested_serial_number}/borrow", params: payload, as: :json }

    let!(:book) { create(:book, serial_number:, deleted_at:) }
    let!(:user) { create(:user, card_number: "000123", name: "Anna Kowalska", email: "anna@example.com") }
    let(:serial_number) { "004521" }
    let(:deleted_at) { nil }
    let(:requested_serial_number) { serial_number }
    let(:payload) { { card_number: } }
    let(:card_number) { "000123" }

    around { |example| travel_to(Time.utc(2026, 12, 14, 10)) { example.run } }

    it "lends the book to the user for 30 days and responds with 201", :aggregate_failures do
      borrow_book

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to eq(
        "borrowed_at" => "2026-12-14T10:00:00.000Z", "due_at" => "2027-01-13T10:00:00.000Z",
        "returned_at" => nil,
        "user" => { "card_number" => "000123", "name" => "Anna Kowalska", "email" => "anna@example.com" }
      )
      expect(book.current_loan.user).to eq(user)
    end

    context "when the book is already borrowed" do
      let!(:current_loan) { create(:loan, book:) }

      it "responds with 409", :aggregate_failures do
        borrow_book

        expect(response).to have_http_status(:conflict)
        expect(response.parsed_body).to eq("error" => "Book is already borrowed")
      end
    end

    context "with an unknown card number" do
      let(:card_number) { "999999" }

      it "responds with 404 and lends nothing", :aggregate_failures do
        borrow_book

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "User not found")
        expect(book.loans).to be_empty
      end
    end

    context "without a card number" do
      let(:payload) { {} }

      it "responds with 400", :aggregate_failures do
        borrow_book

        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body).to eq("error" => "card_number is required")
      end
    end

    context "with a body that is not valid JSON" do
      subject(:borrow_book) do
        post "/books/#{requested_serial_number}/borrow",
             params: '{"card_number": "000123"', headers: { "CONTENT_TYPE" => "application/json" }
      end

      it "responds with 400 and lends nothing", :aggregate_failures do
        borrow_book

        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body).to eq("error" => "Request body is not valid JSON")
        expect(book.loans).to be_empty
      end
    end

    [["000123"], { "number" => "000123" }].each do |not_a_single_value|
      context "with a card number given as #{not_a_single_value.class.name.downcase}" do
        let(:card_number) { not_a_single_value }

        it "responds with 400 and lends nothing", :aggregate_failures do
          borrow_book

          expect(response).to have_http_status(:bad_request)
          expect(book.loans).to be_empty
        end
      end
    end

    context "with an unknown serial number" do
      let(:requested_serial_number) { "999999" }

      it "responds with 404", :aggregate_failures do
        borrow_book

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "Book not found")
      end

      context "and without a card number" do
        let(:payload) { {} }

        it "responds with 404, as the book is looked up first", :aggregate_failures do
          borrow_book

          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("error" => "Book not found")
        end
      end
    end

    context "when the book is deleted" do
      let(:deleted_at) { 1.day.ago }

      it "responds with 404", :aggregate_failures do
        borrow_book

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "Book not found")
      end
    end
  end

  describe "POST /books/:serial_number/return" do
    subject(:return_book) { post "/books/#{requested_serial_number}/return" }

    let!(:book) { create(:book, serial_number:, deleted_at:) }
    let(:serial_number) { "004521" }
    let(:deleted_at) { nil }
    let(:requested_serial_number) { serial_number }

    around { |example| travel_to(Time.utc(2026, 12, 20, 10)) { example.run } }

    context "when the book is out" do
      let!(:loan) { create(:loan, book:, user:, borrowed_at: Time.utc(2026, 12, 14, 10)) }
      let(:user) { create(:user, card_number: "000123", name: "Anna Kowalska", email: "anna@example.com") }

      it "closes the loan now and responds with 200", :aggregate_failures do
        return_book

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "borrowed_at" => "2026-12-14T10:00:00.000Z", "due_at" => "2027-01-13T10:00:00.000Z",
          "returned_at" => "2026-12-20T10:00:00.000Z",
          "user" => { "card_number" => "000123", "name" => "Anna Kowalska", "email" => "anna@example.com" }
        )
        expect(book.current_loan).to be_nil
      end
    end

    context "when the book is not borrowed" do
      it "responds with 409", :aggregate_failures do
        return_book

        expect(response).to have_http_status(:conflict)
        expect(response.parsed_body).to eq("error" => "Book is not borrowed")
      end
    end

    context "with an unknown serial number" do
      let(:requested_serial_number) { "999999" }

      it "responds with 404", :aggregate_failures do
        return_book

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "Book not found")
      end
    end

    context "when the book is deleted" do
      let(:deleted_at) { 1.day.ago }

      it "responds with 404", :aggregate_failures do
        return_book

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "Book not found")
      end
    end
  end

  describe "DELETE /books/:serial_number" do
    subject(:delete_book) { delete "/books/#{requested_serial_number}" }

    let!(:book) { create(:book, serial_number:, deleted_at:) }
    let(:serial_number) { "004521" }
    let(:deleted_at) { nil }
    let(:requested_serial_number) { serial_number }

    it "soft-deletes the book and responds with 204", :aggregate_failures do
      delete_book

      expect(response).to have_http_status(:no_content)
      expect(response.body).to be_empty
      expect(book.reload.deleted_at).to be_present
    end

    context "when the book is borrowed" do
      let!(:loan) { create(:loan, book:) }

      it "responds with 409 and keeps the book", :aggregate_failures do
        delete_book

        expect(response).to have_http_status(:conflict)
        expect(response.parsed_body).to eq("error" => "Book is borrowed and cannot be deleted")
        expect(book.reload.deleted_at).to be_nil
      end
    end

    context "with an unknown serial number" do
      let(:requested_serial_number) { "999999" }

      it "responds with 404", :aggregate_failures do
        delete_book

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "Book not found")
      end
    end

    context "when the book is already deleted" do
      let(:deleted_at) { 1.day.ago }

      it "responds with 404", :aggregate_failures do
        delete_book

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "Book not found")
      end
    end
  end

  # Counts the SQL queries run by the block (schema lookups and cache hits excluded).
  def count_queries(&block)
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end
end

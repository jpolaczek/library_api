require "rails_helper"

RSpec.describe "Books", type: :request do
  describe "GET /books" do
    it "lists books by serial number, each available or borrowed", :aggregate_failures do
      borrowed = create(:book, serial_number: "000002", title: "Lalka", author: "Bolesław Prus")
      create(:book, serial_number: "000001", title: "Solaris", author: "Stanisław Lem")
      user = create(:user, card_number: "000123", name: "Anna Kowalska")
      create(:loan, book: borrowed, user:, borrowed_at: Time.utc(2026, 12, 1, 10, 0))

      get "/books"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        [
          {
            "serial_number" => "000001", "title" => "Solaris", "author" => "Stanisław Lem",
            "status" => "available", "current_loan" => nil
          },
          {
            "serial_number" => "000002", "title" => "Lalka", "author" => "Bolesław Prus",
            "status" => "borrowed",
            "current_loan" => {
              "borrowed_at" => "2026-12-01T10:00:00.000Z",
              "user" => { "card_number" => "000123", "name" => "Anna Kowalska" }
            }
          }
        ]
      )
    end

    it "shows a book as available again once its loan is returned" do
      create(:loan, :returned, book: create(:book, serial_number: "000001"))

      get "/books"

      expect(response.parsed_body).to contain_exactly(
        a_hash_including("serial_number" => "000001", "status" => "available", "current_loan" => nil)
      )
    end

    it "leaves out deleted books" do
      create(:book, serial_number: "000001")
      create(:book, :deleted, serial_number: "000002")

      get "/books"

      expect(response.parsed_body.pluck("serial_number")).to eq(["000001"])
    end

    it "does not query the database once per book" do
      create(:loan)
      queries_for_one_book = count_queries { get "/books" }
      create_list(:loan, 3)
      create(:book)

      expect(count_queries { get "/books" }).to eq(queries_for_one_book)
    end

    def count_queries(&block)
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
      count
    end
  end

  describe "DELETE /books/:serial_number" do
    it "soft-deletes the book and responds with 204", :aggregate_failures do
      book = create(:book, serial_number: "004521")

      delete "/books/004521"

      expect(response).to have_http_status(:no_content)
      expect(response.body).to be_empty
      expect(book.reload.deleted_at).to be_present
    end

    it "responds with 404 for an unknown serial number", :aggregate_failures do
      delete "/books/999999"

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).to eq("error" => "Book not found")
    end

    it "responds with 404 for a book that is already deleted", :aggregate_failures do
      create(:book, :deleted, serial_number: "004521")

      delete "/books/004521"

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).to eq("error" => "Book not found")
    end
  end
end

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
                "borrowed_at" => "2026-12-01T10:00:00.000Z",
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

    def count_queries(&block)
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
      count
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
end

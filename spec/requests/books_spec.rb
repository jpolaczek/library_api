require "rails_helper"

RSpec.describe "Books", type: :request do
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

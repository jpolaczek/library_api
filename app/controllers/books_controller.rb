class BooksController < ApplicationController
  def destroy
    Book.not_deleted.find_by!(serial_number: params[:serial_number]).soft_delete!
    head :no_content
  end
end

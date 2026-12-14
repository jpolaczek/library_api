# Serves a list in pages: ?page=2&per_page=10. For the lists that grow
# without limit: the catalogue and a book's borrowing history.
module Pagination
  extend ActiveSupport::Concern

  DEFAULT_PER_PAGE = 25
  MAX_PER_PAGE = 100

  # A page or per_page that is not a valid number. The API responds with 400.
  class InvalidParameter < StandardError; end

  included do
    rescue_from InvalidParameter do |error|
      render json: { error: error.message }, status: :bad_request
    end
  end

  private

  # The records on the requested page, and the page's description for the
  # response. page and per_page are the query's values, nil when not given.
  def paginate(records, page:, per_page:)
    page = page_number(page)
    per_page = page_size(per_page)
    total_count = records.count
    total_pages = total_count.fdiv(per_page).ceil

    # Past the last page there is nothing to fetch, so no offset, however
    # large, reaches the database.
    records = page > total_pages ? records.none : records.offset((page - 1) * per_page).limit(per_page)

    [records, { page:, per_page:, total_count:, total_pages: }]
  end

  def page_number(value)
    return 1 if value.nil?

    positive_integer(value) or raise InvalidParameter, "page must be a positive integer"
  end

  def page_size(value)
    return DEFAULT_PER_PAGE if value.nil?

    size = positive_integer(value)
    return size if size && size <= MAX_PER_PAGE

    raise InvalidParameter, "per_page must be an integer from 1 to #{MAX_PER_PAGE}"
  end

  # The value as an integer if it is a whole number above zero, written in
  # digits; nil for anything else, an array or a hash included.
  def positive_integer(value)
    digits = value.to_s
    number = digits.to_i if digits.match?(/\A\d+\z/)
    number if number&.positive?
  end
end

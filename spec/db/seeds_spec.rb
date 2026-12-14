require "rails_helper"

RSpec.describe "db/seeds.rb" do
  subject(:seed) { Rails.application.load_seed }

  it "creates the sample users and books", :aggregate_failures do
    seed

    expect(User.pluck(:card_number)).to contain_exactly("000001", "000002", "000003")
    expect(Book.pluck(:serial_number)).to contain_exactly("000001", "000002", "000003", "000004", "000005")
  end

  it "can be run again without changing anything" do
    seed

    # Not `seed` again: subject is memoized, so a second call would not run anything.
    expect { Rails.application.load_seed }
      .not_to(change { [User.count, Book.count, User.maximum(:updated_at), Book.maximum(:updated_at)] })
  end
end

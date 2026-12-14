require "rails_helper"

RSpec.describe "Health check", type: :request do
  subject(:check_health) { get rails_health_check_path }

  it "responds with 200 when the app boots" do
    check_health

    expect(response).to have_http_status(:ok)
  end
end

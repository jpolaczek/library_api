class ApplicationController < ActionController::API
  rescue_from ActiveRecord::RecordNotFound do |error|
    render json: { error: "#{error.model} not found" }, status: :not_found
  end

  rescue_from ActionController::ParameterMissing do |error|
    render json: { error: "#{error.param} is required" }, status: :bad_request
  end

  # Raised when the action first reads params from a JSON body that does not parse.
  rescue_from ActionDispatch::Http::Parameters::ParseError do
    render json: { error: "Request body is not valid JSON" }, status: :bad_request
  end
end

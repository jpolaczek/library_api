Rails.application.routes.draw do
  # Books are identified by their public serial number, not the database id.
  resources :books, only: %i[index show destroy], param: :serial_number

  # Returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check
end

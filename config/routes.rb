Rails.application.routes.draw do
  # Books are identified by their public serial number, not the database id.
  resources :books, only: %i[index show create destroy], param: :serial_number do
    member do
      post :borrow
      # `return` is a Ruby keyword, so the action has a longer name.
      post :return, action: :return_book
    end
  end

  # Returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check
end

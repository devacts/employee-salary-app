Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  root "home#index"

  namespace :api do
    namespace :v1 do
      resources :employees, only: %i[index show create update destroy], constraints: { id: /\d+/ }
      resource :meta, only: :show, controller: "meta"

      namespace :insights do
        resources :countries, only: %i[index show], param: :country_code
      end

      # Keep last: unknown API paths get the JSON error envelope.
      match "*path", to: "errors#not_found", via: :all
    end
  end

  # Keep last: page URLs such as /employees/42 get the frontend app too (ADR 0001).
  get "*path", to: "home#index", constraints: ->(request) {
    !request.path.match?(%r{\A/api(/|\z)}) && request.headers["Accept"].to_s.include?("text/html")
  }
end

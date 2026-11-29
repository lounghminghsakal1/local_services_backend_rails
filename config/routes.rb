Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Swagger UI (static files in public/swagger): open /api-docs in the browser
  get "api-docs", to: redirect("/swagger/index.html")

  # Defines the root path route ("/")
  # root "posts#index"
  namespace :api do
    namespace :v1 do
      resources :service_categories, only: [ :index ]

      namespace :customer do
        post :signup, to: "auth#signup"
        post :login, to: "auth#login"
        get :previous_partners, to: "previous_partners#index"
        resources :addresses, only: [ :index, :create, :update, :destroy ]
        resources :bookings, only: [ :create, :index, :show ] do
          member do
            post :search_decision
            post :preferred_partner_decision
            post :cancel
          end
        end
      end

      namespace :admin do
        post :login, to: "auth#login"
        resources :partners, only: [ :index, :show ]
        resources :bookings, only: [ :show, :index ] do
          member do
            post :manual_assign
            post :broadcast
          end
        end
      end

      namespace :partner do
        post :signup, to: "auth#signup"
        post :login, to: "auth#login"
        get :profile, to: "profile#show"
        patch :location, to: "profile#update_location"
        patch :availability, to: "profile#update_availability"
        resources :services, only: [ :index, :create, :update, :destroy ]
        resources :booking_offers, only: [ :show, :index ] do
          member do
            post :accept
            post :reject
            post :in_progress
            post :complete
          end
        end
      end
    end
  end
end

Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  resources :users, only: [:new, :show, :edit, :update, :create, :index]
  get "register" => "users#new"

  resource :session, only: [:new, :create, :destroy]
  resource :language, only: [:update]
  get "signin" => "sessions#new"

  resources :rounds, only: [:show, :new, :create, :destroy] do
    resources :audiences, only: [:new, :create]
    # Joining without an account, with the passcode if the meeting has one
    resources :guests, only: [:new, :create]
    resources :agenda_items, only: [:index] do
      resources :votes, only: [:create]
    end
  end

  namespace :owner do
    resources :rounds, only: [] do
      resources :audiences, only: [:index, :edit, :update, :destroy]
      resource :passcode, only: [:create, :destroy]
      resources :agenda_items, only: [:new, :create, :show, :edit, :update, :destroy, :index] do
        # Hidden from attendees' voting page until shown
        resource :hiding, only: [:create, :destroy]
      end
      get "results" => "agenda_items#result"
      # One item's results on a page of its own, to screenshot and share with attendees
      get "results/:id" => "agenda_items#result_item", as: :result_item
      get "minutes" => "agenda_items#minutes"
    end
  end

  namespace :admin do
    get "dashboard" => "dashboard#index"
  end

  # Defines the root path route ("/")
  root "pages#home"
end

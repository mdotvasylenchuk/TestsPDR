Rails.application.routes.draw do
  resource :session, only: [:new, :create, :destroy]
  resource :registration, only: [:new, :create]
  resource :profile, only: [:edit, :update]
  root "sections#index"
  resources :sections, only: :index
  resources :questions, only: [:index, :show] do
    resources :answer_attempts, only: :create
  end
  resources :question_images, only: :show
  resource :statistics, only: :show, controller: "statistics"
  get "statistics/questions/:id", to: "statistics#question", as: :statistics_question
  resources :exams, only: [:create, :show, :destroy] do
    post :expire, on: :member
    post :abandon, on: :member
    resources :exam_questions, only: :update
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  get "manifest.json" => "rails/pwa#manifest", as: :pwa_manifest
  get "offline", to: "offline#show"
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker, defaults: { format: :js }

  # Defines the root path route ("/")
  # root "posts#index"
end

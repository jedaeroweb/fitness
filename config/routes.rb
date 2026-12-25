Rails.application.routes.draw do
  # 상품 화면에서 끌어서 순서 바꾸기
  concern(:movable) { patch :move, on: :member }
  # 사용/미사용 스위치
  concern(:switchable) { patch :toggle_enable, on: :member }

  root 'home#index'

  # 기능, 요금 소개
  get 'features', to: 'features#index'
  get 'pricing', to: 'pricing#index'

  # 고객지원
  resources :faqs, only: [:index]
  resource :manual, only: [:show]

  # 관리자 체험
  resource :demo, only: [:create]

  resources :product_categories
  resources :products
  resources :trainers
  resources :exercises
  resources :messages
  resources :check_ins
  resources :pts
  resources :user_branches
  resources :user_weights, only: [:new, :create]

  # 로그인, 비밀번호 재설정, 회원정보
  scope '/users', module: 'users' do
    get    'login',  to: 'sessions#new',     as: :new_user_session
    post   'login',  to: 'sessions#create',  as: :user_session
    delete 'logout', to: 'sessions#destroy', as: :destroy_user_session

    match 'auth/:provider/callback', to: 'omniauth_callbacks#create', via: [:get, :post]
    # 키가 있는 서비스는 OmniAuth 가 먼저 받으므로, 여기에는 키가 없는 서비스만 온다.
    post 'auth/:provider', to: 'omniauth_callbacks#unavailable'

    resource :password, only: [:new, :create, :edit, :update], as: :user_password

    get 'new',  to: 'registrations#new',  as: :new_user_registration
    get 'edit', to: 'registrations#edit', as: :edit_user_registration
  end
  resource :user_registration, path: 'users', controller: 'users/registrations', only: [:create, :update, :destroy]

  get '/login', to: 'users/sessions#new'

  # 관리자
  namespace :admin do
    root to: 'home#index'

    get 'home/settings', :to=>'home#settings', as: 'home_setting'
    get 'home/enrolls/:id', :to=>'home#enrolls', as: 'home_enrolls'
    get 'home/stops/:id', :to=>'home#stops', as: 'home_stops'
    get 'home/locker_rentals/:id', :to=>'home#locker_rentals', as: 'home_locker_rentals'
    get 'home/sports_wear_rentals/:id', :to=>'home#sports_wear_rentals', as: 'home_sports_wear_rentals'
    get 'home/check_ins/:id', :to=>'home#check_ins', as: 'home_check_ins'
    get 'home/accounts/:id', :to=>'home#accounts', as: 'home_accounts'
    get 'home/body_indexes/:id', :to=>'home#body_indexes', as: 'home_body_indexes'
    get 'home/memos/:id', :to=>'home#memos', as: 'home_memos'
    get 'home/counsels/:id', :to=>'home#counsels', as: 'home_counsels'
    get 'home/reservations/:id', :to=>'home#reservations', as: 'home_reservations'
    get 'home/messages/:id', :to=>'home#messages', as: 'home_messages'
    get 'users/select', :to=>'users#select', as: 'user_select'
    get 'users/pick', :to=>'users#pick', as: 'user_pick'
    get 'temp_users/select', :to=>'temp_users#select', as: 'temp_user_select'
    get 'prepared_messages/select', :to=>'prepared_messages#select', as: 'prepared_message_select'
    get 'users', to: 'home#index', as: 'users'
    patch 'branch_switch', to: 'branch_switches#update', as: 'branch_switch'
    get 'webcam', to: 'webcam#index', as: 'webcam'

    get 'employees/users/:id', :to=>'employees#users', as: 'employee_users'
    patch 'employees/users/:id', :to=>'employees#change_users'
    get 'employees/counsels/:id', :to=>'employees#counsels', as: 'employee_counsels'
    patch 'employees/counsels/:id', :to=>'employees#change_counsels'

    resources :user_pictures do
      collection do
        post :create_b64
      end
    end

    resources :admin_pictures do
      collection do
        post :create_b64
      end
    end

    resources :counsels do
      patch :change_manager, on: :member
      post :assign_manager, on: :collection
    end
    resources :groups do
      patch :members, on: :member
    end
    resources :users do
      patch :field, on: :member
    end
    resources :user_contents
    resources :order_contents, except: [:index]
    resources :user_heights, only: [:create, :update, :destroy]
    resources :user_weights, only: [:create, :destroy]
    resources :temp_users
    resources :check_ins, except: [:edit, :update]
    get 'analysis', to: 'analysis#index', as: 'analysis'
    resource :company, controller: 'company', only: [:show, :edit, :update]
    resources :branches do
      patch :use_group, on: :member
    end
    resources :reservations do
      get :enrolls, on: :collection
      patch :finish, on: :member
    end
    # 매출정보. accounts 의 id 는 상품, account_employees 의 id 는 직원
    resources :accounts, only: [:index, :show]
    resources :account_employees, only: [:index, :show]
    resources :order_days, only: [:index]
    resources :search_ys, only: [:index]
    resources :product_categories
    resources :products, concerns: :movable
    resources :product_contents
    resources :course_categories
    resources :courses, concerns: %i[movable switchable]
    resources :locker_types
    resources :lockers, concerns: %i[movable switchable]
    resources :sports_wears, concerns: :movable
    resources :orders
    resources :searches
    resources :enrolls, except: [:show] do
      member do
        get :finish
        patch :finish, action: :update_finish
      end
    end
    resources :locker_rentals, except: [:show] do
      get :available, on: :collection
      member do
        get :move
        patch :move, action: :update_move
        get :finish
        patch :finish, action: :update_finish
      end
    end
    resources :user_stops, except: [:index, :show] do
      get :orders, on: :collection
    end
    resources :locker_breakdowns, only: [:new, :create, :destroy]
    resources :sports_wear_rentals
    resources :messages, except: [:edit, :update]
    resources :message_contents, only: [:show]
    resources :message_receivers, only: [:destroy]
    resources :prepared_messages, concerns: :switchable
    resources :prepared_message_contents
    resources :points
    # 화면의 주소(페이지 링크 등)가 employees 로 나오게 admins 보다 먼저 둔다.
    resources :employees, controller: "admins" do
      patch :field, on: :member
    end
    resources :admins
    resources :admins_users
    resources :notices
    resources :visit_routes
    resources :jobs
    resources :counsel_edit_logs, only: [:index, :show, :destroy]

    # 관리자메뉴의 역할관리, 권한관리
    resources :roles, except: [:show]
    resource :permissions, only: [:show, :update, :destroy]

    # 수정요청
    resources :error_reports, only: [:index, :show, :new, :create]

    # FC 미지정 회원
    resources :no_fcs, only: [:index]
    patch 'no_fcs', to: 'no_fcs#update'

    # 관리자메뉴. 아직 경로만 있고 컨트롤러는 없다.
    resources :counsel_requests
    resources :user_stop_requests
    resources :centers
    resources :order_block_excels
    resources :enroll_pts
    resources :order_edit_logs
    resources :account_edit_logs
  end

end

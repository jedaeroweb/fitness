class Users::RegistrationsController < ApplicationController
  skip_before_action :keep_demo_read_only, only: :create
  before_action :redirect_if_authenticated, only: [:new, :create]
  before_action :set_oauth, only: [:new, :create]
  before_action :require_authentication, only: [:edit, :update, :destroy]
  rate_limit to: 10, within: 1.hour, only: :create,
             with: -> { redirect_to new_user_registration_path, alert: t('auth.registrations.rate_limited') }

  # 헬스클럽 운영자의 무료 가입. 회원은 관리자가 등록한다.
  def new
    @signup = CenterSignup.new(plan: ServiceLevel::PLANS.values.include?(params[:plan]) ? params[:plan] : 'free',
                               name: @oauth&.dig('name'), email: @oauth&.dig('email'))
    # SNS에 다녀와도 고른 상품을 잊지 않는다.
    session[:signup_plan] = @signup.plan unless @oauth
  end

  def create
    @signup = CenterSignup.new(sign_up_params)
    @signup.oauth = @oauth

    if @signup.save
      start_new_session_for @signup.user
      redirect_to admin_root_path, notice: t(@signup.paid_plan? ? 'auth.registrations.signed_up_paid' : 'auth.registrations.signed_up', plan: t("plans.names.#{@signup.plan}")), status: :see_other
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @user = current_user
  end

  # 정보를 바꾸려면 현재 비밀번호가 필요하다. SNS로만 가입해서 비밀번호가 없으면 묻지 않는다.
  def update
    @user = current_user
    attributes = account_update_params
    current_password = attributes.delete(:current_password)
    attributes = attributes.except(:password, :password_confirmation) if attributes[:password].blank?

    if update_with_password(current_password, attributes)
      # 비밀번호가 바뀌면 다른 기기의 로그인을 모두 끊는다.
      @user.sessions.where.not(id: Current.session.id).destroy_all if attributes.key?(:password)
      redirect_to root_path, notice: t('auth.registrations.updated'), status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    user = current_user
    terminate_session
    user.destroy
    redirect_to root_path, notice: t('auth.registrations.destroyed'), status: :see_other
  end

  private

  # SNS로 확인을 마치고 센터 정보를 적는 중이면 그 SNS 계정. 주소에 sns 가 없으면 보통의 이메일 가입이다.
  def set_oauth
    return if params[:sns].blank?

    @oauth = pending_oauth
    redirect_to new_user_session_path, alert: t('auth.oauth.signup_expired') unless @oauth
  end

  def update_with_password(current_password, attributes)
    return @user.update(attributes) if @user.password_digest.blank? || @user.authenticate(current_password.to_s)

    @user.assign_attributes(attributes)
    @user.valid?
    @user.errors.add(:current_password, current_password.blank? ? :blank : :invalid)
    false
  end

  def sign_up_params
    params.require(:user).permit(:center, :name, :email, :password, :plan)
  end

  def account_update_params
    params.require(:user).permit(:name, :email, :password, :password_confirmation, :current_password)
  end
end

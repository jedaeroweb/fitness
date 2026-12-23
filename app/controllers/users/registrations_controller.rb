class Users::RegistrationsController < ApplicationController
  before_action :redirect_if_authenticated, only: [:new, :create]
  before_action :require_authentication, only: [:edit, :update, :destroy]
  rate_limit to: 10, within: 1.hour, only: :create,
             with: -> { redirect_to new_user_registration_path, alert: t('auth.registrations.rate_limited') }

  # 헬스클럽 운영자의 무료 가입. 회원은 관리자가 등록한다.
  def new
    @signup = CenterSignup.new(plan: ServiceLevel::PLANS.values.include?(params[:plan]) ? params[:plan] : 'free')
  end

  def create
    @signup = CenterSignup.new(sign_up_params)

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

  # 정보를 바꾸려면 현재 비밀번호가 필요하다.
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

  def update_with_password(current_password, attributes)
    return @user.update(attributes) if @user.authenticate(current_password.to_s)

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

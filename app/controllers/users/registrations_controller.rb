class Users::RegistrationsController < ApplicationController
  before_action :redirect_if_authenticated, only: [:new, :create]
  before_action :require_authentication, only: [:edit, :update, :destroy]

  def new
    @user = User.new
  end

  def create
    @user = User.new(sign_up_params)
    # 빈 비밀번호는 has_secure_password가 조용히 무시하므로 직접 막는다.
    @user.errors.add(:password, :blank) if @user.password.blank?

    if @user.errors.empty? && @user.save
      start_new_session_for @user
      redirect_to root_path, notice: t('auth.registrations.signed_up'), status: :see_other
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
    params.require(:user).permit(:name, :email, :password, :password_confirmation)
  end

  def account_update_params
    params.require(:user).permit(:name, :email, :password, :password_confirmation, :current_password)
  end
end

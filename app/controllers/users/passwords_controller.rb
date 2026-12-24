class Users::PasswordsController < ApplicationController
  before_action :set_user_by_token, only: [:edit, :update]
  rate_limit to: 10, within: 3.minutes, only: :create,
             with: -> { redirect_to new_user_password_path, alert: t('auth.sessions.rate_limited') }

  def new
  end

  def create
    user = User.find_by(email: params.expect(user: [:email])[:email].to_s)
    PasswordsMailer.reset(user).deliver_later if user

    # 가입 여부가 드러나지 않도록 항상 같은 안내를 보여준다.
    redirect_to new_user_session_path, notice: t('auth.passwords.sent')
  end

  def edit
  end

  def update
    attributes = params.expect(user: [:password, :password_confirmation])
    # 빈 비밀번호는 has_secure_password가 조용히 무시하므로 직접 막는다.
    @user.errors.add(:password, :blank) if attributes[:password].blank?

    if @user.errors.empty? && @user.update(attributes)
      @user.sessions.destroy_all
      flash[:email_login] = true
      redirect_to new_user_session_path, notice: t('auth.passwords.updated'), status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_user_by_token
    @user = User.find_by_password_reset_token!(params[:token])
  rescue ActiveSupport::MessageVerifier::InvalidSignature, ActiveRecord::RecordNotFound
    redirect_to new_user_password_path, alert: t('auth.passwords.invalid_token')
  end
end

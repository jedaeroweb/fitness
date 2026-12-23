class PasswordsMailer < ApplicationMailer
  def reset(user)
    @user = user
    url_options = { token: user.password_reset_token }
    url_options[:locale] = I18n.locale unless I18n.locale == I18n.default_locale
    @reset_url = edit_user_password_url(url_options)

    mail subject: t('auth.mailer.subject'), to: user.email
  end
end

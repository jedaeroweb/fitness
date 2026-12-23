class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAIL_FROM", "admin@jedaeroweb.co.kr")
  layout "mailer"
end

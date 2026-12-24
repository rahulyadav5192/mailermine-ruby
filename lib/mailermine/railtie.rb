# frozen_string_literal: true

module MailerMine
  # Registers the :mailermine ActionMailer delivery method.
  class Railtie < ::Rails::Railtie
    initializer "mailermine.action_mailer" do
      ActiveSupport.on_load(:action_mailer) do
        add_delivery_method :mailermine, MailerMine::Mailer
      end
    end
  end
end

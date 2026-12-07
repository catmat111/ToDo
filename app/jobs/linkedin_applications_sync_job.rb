# For users with a LinkedIn portability token: brings in the applications made on LinkedIn
# since last time (JobApplications::LinkedinApiSync, daily) and checks which contacts wrote
# to them (Contacts::LinkedinMessagesSync, every half hour and when the contacts page is
# stale), with a notification for each kind of news and a refresh of the contacts page.
# An expired token is reported at most once a week.
#
#   LinkedinApplicationsSyncJob.perform_later                       # everything, everyone
#   LinkedinApplicationsSyncJob.perform_later("messages", user.id)  # one user's inbox
class LinkedinApplicationsSyncJob < ApplicationJob
  queue_as :default

  def perform(kind = "all", user_id = nil)
    users = User.where.not(linkedin_token: [ nil, "" ])
    users = users.where(id: user_id) if user_id
    users.find_each { |user| sync(user, messages_only: kind == "messages") }
  end

  private
    def notify_applications(user, created)
      user.notifications.create!(
        notification_type: "application",
        title: created == 1 ? "1 candidatura nova do LinkedIn" : "#{created} candidaturas novas do LinkedIn",
        body: "Trouxe-as automaticamente do LinkedIn (Easy Apply incluído)."
      )
    end

    def notify_messages(user, contacts)
      names = contacts.map(&:name)
      user.notifications.create!(
        notification_type: "application", notifiable: contacts.first, # opens the contacts page
        title: contacts.one? ? "#{names.first} enviou-te mensagem" : "#{contacts.size} recrutadores enviaram-te mensagem",
        body: "#{names.first(3).to_sentence(last_word_connector: " e ")}#{" e outros" if names.size > 3} — vê em Contactos."
      )
    end

    def sync(user, messages_only:)
      summary, waiting = Time.use_zone(user.time_zone) do
        [ (JobApplications::LinkedinApiSync.call(user) unless messages_only), Contacts::LinkedinMessagesSync.call(user) ]
      end
      notify_applications(user, summary.created) if summary&.created&.positive?
      notify_messages(user, waiting) if waiting.any?
      Turbo::StreamsChannel.broadcast_refresh_to(user, :contacts)
    rescue LinkedinPortabilityClient::AuthError => e
      recent = user.notifications.where(title: "Ligação ao LinkedIn expirou").where(created_at: 7.days.ago..).exists?
      user.notifications.create!(notification_type: "system", title: "Ligação ao LinkedIn expirou", body: "#{e.message.upcase_first}.") unless recent
    rescue LinkedinPortabilityClient::Error, ArgumentError, CSV::MalformedCSVError => e
      Rails.logger.warn("[linkedin_sync] user #{user.id}: #{e.message}")
    end
end

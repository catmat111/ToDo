module Contacts
  # Finds which of the user's contacts wrote to them on LinkedIn (portability API, INBOX)
  # and keeps on each contact the last message exchanged in their conversations — theirs
  # or the user's (last_message_from_me) — and whether it's still waiting for an answer
  # (they wrote last in a conversation).
  #
  #   Contacts::LinkedinMessagesSync.call(user)  # => contacts that now wait for an answer
  #
  # A contact marked "Concluído" (reply_dismissed_at) waits again only for a newer message.
  # A conversation belongs to a contact who sent a message in it — by profile URL, else by name.
  # Field names follow LinkedIn's messages export (FROM, SENDER PROFILE URL, DATE, CONTENT,
  # CONVERSATION ID…), matched loosely as the API doesn't document them.
  class LinkedinMessagesSync
    FIELDS = {
      conversation: [ "CONVERSATION ID", "conversationId" ],
      from: [ "FROM", "sender", "senderName" ],
      sender_url: [ "SENDER PROFILE URL", "senderProfileUrl" ],
      date: [ "DATE", "sentAt", "createdAt" ],
      subject: [ "SUBJECT" ],
      content: [ "CONTENT", "body", "text" ]
    }.freeze
    EXCERPT = 280

    Message = Data.define(:conversation, :from, :sender_url, :at, :text)

    def self.call(user, client: LinkedinPortabilityClient.new(user.linkedin_token))
      new(user, client.messages).call
    end

    def initialize(user, rows)
      @user = user
      @messages = rows.filter_map { |row| message(row) }
    end

    def call
      contacts = @user.contacts.to_a
      by_url = contacts.select(&:linkedin_url).index_by { |c| profile_key(c.linkedin_url) }.except(nil)
      by_name = contacts.index_by { |c| c.name.downcase.squish }
      sender = ->(m) { by_url[profile_key(m.sender_url)] || by_name[m.from.downcase.squish] }
      conversations = @messages.group_by(&:conversation)

      newly_waiting = []
      @messages.group_by(&sender).each do |contact, sent|
        next unless contact
        exchanged = conversations.values_at(*sent.map(&:conversation).uniq).flatten
        last = exchanged.max_by(&:at) # theirs or the user's
        last_theirs = sent.max_by(&:at)
        waiting = sent.map(&:conversation).uniq.any? { |id| sender.(conversations[id].max_by(&:at)) == contact }
        waiting = false if contact.reply_dismissed_at && last_theirs.at <= contact.reply_dismissed_at # marked "Concluído"
        newly_waiting << contact if waiting && (!contact.awaiting_reply? || contact.last_message_at.nil? || last_theirs.at > contact.last_message_at)
        contact.update!(last_message_at: last.at, last_message_excerpt: last.text.truncate(EXCERPT),
                        last_message_from_me: sender.(last) != contact, awaiting_reply: waiting)
      end
      @user.update_column(:linkedin_messages_synced_at, Time.current)
      newly_waiting
    end

    private
      def message(row)
        keyed = row.to_h.transform_keys { |key| squash(key) }
        value = ->(field) { FIELDS[field].lazy.map { |name| keyed[squash(name)] }.find(&:present?).to_s.strip }
        at = (Time.zone.parse(value.(:date)) rescue nil)
        return nil if at.nil? || value.(:from).blank?

        text = [ value.(:subject).presence, value.(:content).presence ].compact.join(" — ")
        text = Loofah.fragment(text).text(encode_special_chars: false).tr("\u00A0", " ").squish # tags out, "&nbsp;" decoded
        Message.new(conversation: value.(:conversation).presence || value.(:from), from: value.(:from),
                    sender_url: value.(:sender_url).presence, at: at, text: text.presence || "(sem texto)")
      end

      # "https://www.linkedin.com/in/ana-silva/" and "linkedin.com/in/Ana-Silva" are the same person.
      def profile_key(url)
        url.to_s[%r{linkedin\.com/in/([^/?#]+)}i, 1]&.downcase
      end

      def squash(name) = I18n.transliterate(name.to_s).downcase.gsub(/[^a-z0-9]/, "")
  end
end

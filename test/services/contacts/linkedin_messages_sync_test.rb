require "test_helper"

module Contacts
  class LinkedinMessagesSyncTest < ActiveSupport::TestCase
    FakeClient = Struct.new(:rows) do
      def messages = rows
    end

    setup do
      @user = users(:one)
      @ana = @user.contacts.create!(name: "Ana Silva", role: "IT Recruiter", linkedin_url: "https://www.linkedin.com/in/anasilva/")
      @rui = @user.contacts.create!(name: "Rui Lopes", role: "Talent Acquisition")
      @marta = @user.contacts.create!(name: "Marta Reis")
    end

    def msg(conv, from, date, content, url: nil)
      { "CONVERSATION ID" => conv, "FROM" => from, "SENDER PROFILE URL" => url, "DATE" => date, "CONTENT" => content }
    end

    test "marks who wrote, and who is still waiting for an answer" do
      rows = [
        # Ana wrote last: waiting (matched by profile URL, though the name differs)
        msg("c1", "Ana Utilizadora", "2026-10-20 09:00:00 UTC", "Bom dia!"),
        msg("c1", "Ana S.", "2026-10-20 10:00:00 UTC", "<p>Olá!&nbsp;Tenho uma vaga para ti.</p>", url: "https://www.linkedin.com/in/AnaSilva"),
        # Rui wrote, then the user answered: not waiting (matched by name)
        msg("c2", "Rui Lopes", "2026-10-19 09:00:00 UTC", "Podemos falar?"),
        msg("c2", "Ana Utilizadora", "2026-10-19 12:00:00 UTC", "Claro!"),
        # someone who isn't a contact
        msg("c3", "Desconhecido", "2026-10-18 09:00:00 UTC", "Spam")
      ]
      waiting = LinkedinMessagesSync.call(@user, client: FakeClient.new(rows))

      assert_equal [ @ana ], waiting
      @ana.reload
      assert @ana.awaiting_reply?
      assert_equal Time.utc(2026, 10, 20, 10), @ana.last_message_at
      assert_equal "Olá! Tenho uma vaga para ti.", @ana.last_message_excerpt
      @rui.reload
      assert_not @rui.awaiting_reply?
      assert_equal "Claro!", @rui.last_message_excerpt # the last message exchanged, the user's
      assert @rui.last_message_from_me?
      assert_equal Time.utc(2026, 10, 19, 12), @rui.last_message_at
      assert_not @ana.last_message_from_me?
      assert_nil @marta.reload.last_message_at

      assert_empty LinkedinMessagesSync.call(@user, client: FakeClient.new(rows)) # nothing new the second time
    end

    test "a message marked «Concluído» stays done until a newer one arrives" do
      first = [ msg("c1", "Rui Lopes", "2026-10-20 10:00:00 UTC", "Obrigado pelo teu tempo!") ]
      LinkedinMessagesSync.call(@user, client: FakeClient.new(first))
      @rui.reload.dismiss_reply!

      assert_empty LinkedinMessagesSync.call(@user, client: FakeClient.new(first))
      assert_not @rui.reload.awaiting_reply?
      assert @rui.reply_dismissed?

      newer = first + [ msg("c1", "Rui Lopes", 1.minute.from_now.utc.to_s, "Afinal, tens disponibilidade amanhã?") ]
      assert_equal [ @rui ], LinkedinMessagesSync.call(@user, client: FakeClient.new(newer))
      assert @rui.reload.awaiting_reply?
      assert_not @rui.reply_dismissed?
    end
  end
end

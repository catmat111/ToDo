# "Concluído" on a LinkedIn message that needs no answer: the inbox sync leaves messages
# up to this moment alone, so only a newer one makes the contact wait for a reply again.
class AddReplyDismissedAtToContacts < ActiveRecord::Migration[8.1]
  def change
    add_column :contacts, :reply_dismissed_at, :datetime
  end
end

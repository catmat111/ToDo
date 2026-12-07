# The contact card shows the last message exchanged with the contact — theirs or the
# user's ("Tu: …"), so it needs to know who sent it.
class AddLastMessageFromMeToContacts < ActiveRecord::Migration[8.1]
  def change
    add_column :contacts, :last_message_from_me, :boolean, default: false, null: false
  end
end

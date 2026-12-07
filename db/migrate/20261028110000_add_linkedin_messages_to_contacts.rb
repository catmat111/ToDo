# The latest LinkedIn message a contact sent (from the portability API's INBOX), so the
# contacts page can put recruiters who wrote first — and those waiting for an answer.
class AddLinkedinMessagesToContacts < ActiveRecord::Migration[8.1]
  def change
    add_column :contacts, :last_message_at, :datetime
    add_column :contacts, :last_message_excerpt, :text
    add_column :contacts, :awaiting_reply, :boolean, default: false, null: false
    add_index :contacts, [ :user_id, :last_message_at ]
  end
end

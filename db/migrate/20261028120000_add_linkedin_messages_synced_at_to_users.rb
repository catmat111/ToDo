# When the LinkedIn inbox was last read, so the contacts page can say how fresh it is
# and read it again (in the background) when it's stale.
class AddLinkedinMessagesSyncedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :linkedin_messages_synced_at, :datetime
  end
end

# Token for LinkedIn's Member Data Portability API (EU/EEA members read their own data,
# e.g. their connections). Encrypted in the model.
class AddLinkedinTokenToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :linkedin_token, :text
  end
end

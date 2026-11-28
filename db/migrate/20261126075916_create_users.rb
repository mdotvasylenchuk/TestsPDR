class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :login, null: false
      t.string :password_digest, null: false

      t.timestamps
    end
    add_index :users, "lower(login)", unique: true, name: "index_users_on_normalized_login"
  end
end

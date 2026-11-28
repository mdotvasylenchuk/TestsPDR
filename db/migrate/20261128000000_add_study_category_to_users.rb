class AddStudyCategoryToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :study_category, :string, default: "B", null: false
  end
end

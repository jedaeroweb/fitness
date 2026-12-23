class CreateMessagePictures < ActiveRecord::Migration[8.1]
  def change
    create_table :message_pictures do |t|
      t.references :message, null: false
      t.string :picture, null: false
      t.boolean :enable, default: true, null: false
      t.timestamps
    end
  end
end

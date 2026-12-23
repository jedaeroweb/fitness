require 'test_helper'
require 'test_helpers/admin_setup'

class UserBodyTest < ActiveSupport::TestCase
  include AdminSetup

  setup { @user = User.create!(branch: create_branch('b1'), name: '김회원') }

  test 'a member has one height and many weights' do
    @user.create_user_height!(height: 175.5)
    assert_not UserHeight.new(user: @user, height: 180).valid?
    assert_raises(ActiveRecord::RecordNotUnique) { UserHeight.new(user: @user, height: 180).save!(validate: false) }
    [70.5, 69.8].each { |weight| @user.user_weights.create!(weight: weight) }
    assert_equal [175.5, [70.5, 69.8]], [@user.reload.user_height.height, @user.user_weights.order(:id).pluck(:weight)]
    assert_difference(%w[UserHeight.count], -1) { assert_difference('UserWeight.count', -2) { @user.destroy! } }
  end

  test 'impossible values are refused' do
    [nil, 10, 300, 'x'].each do |value|
      assert_not UserHeight.new(user: @user, height: value).valid?
      assert_not UserWeight.new(user: @user, weight: value).valid?
    end
  end
end

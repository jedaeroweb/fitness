# 회원의 고유번호. 숫자 10자리면 출입카드 번호로도 쓴다(AccessController::CARD_NO).
class UserUniqueNumber < ApplicationRecord
  belongs_to :user

  normalizes :unique_number, with: ->(number) { number.strip }

  validates_presence_of :unique_number
  validates_length_of :unique_number, maximum: 60
  validate :number_not_taken, if: -> { unique_number.present? && user && (new_record? || unique_number_changed?) }

  # 출입카드 번호로 쓴다.
  after_save -> { AccessController.sync_later(user) }, if: :saved_change_to_unique_number?
  after_destroy -> { AccessController.sync_later(user) }, unless: :destroyed_by_association

  # 그 지점에서 쓰고 있는 번호. 삭제한 회원의 번호는 전화번호처럼 다시 쓸 수 있다.
  def self.used_in(branch_id)
    joins(:user).where(users: { branch_id: branch_id, enable: true })
  end

  # 전화번호로 만든 카드번호: 지점번호(두 자리부터) + 전화번호 뒷자리, 모두 10자리. humake 의 create_card_no 와 같다.
  # 이미 쓰고 있으면(010-1234-5678 과 011-1234-5678) 뒷자리를 아무 숫자로 한다.
  def self.generate(branch_id, phone)
    digits = phone.to_s.delete('^0-9')
    return if digits.empty?

    prefix = format('%02d', branch_id)
    length = 10 - prefix.size
    number = prefix + digits.rjust(length, '0').last(length)
    number = prefix + SecureRandom.random_number(10**length).to_s.rjust(length, '0') while used_in(branch_id).exists?(unique_number: number)
    number
  end

  private

  def number_not_taken
    errors.add(:unique_number, :taken) if self.class.used_in(user.branch_id).where.not(user_id: user_id).exists?(unique_number: unique_number)
  end
end

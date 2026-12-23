class Message < ApplicationRecord
  # message_send_type_id
  SMS = 1
  PUSH = 2
  PUSH_OR_SMS = 3

  # 목록 탭(type 파라미터)별 message_send_type_id
  SEND_TYPE_IDS = { 'sms' => SMS, 'push' => PUSH }.freeze

  # 이보다 많으면 나누어서 백그라운드로 발송한다.
  SMS_CHUNK = 50
  PUSH_CHUNK = 300

  # 등록 폼에서 선택한 회원
  attr_accessor :user_ids_to_send, :temp_user_ids_to_send

  validates_presence_of :branch_id, :title
  validates :title, length: { maximum: 60 }
  belongs_to :branch
  belongs_to :message_send_type
  has_many :message_receivers, dependent: :destroy
  has_many :users, through: :message_receivers
  has_many :message_temp_receivers, dependent: :destroy
  has_many :temp_users, through: :message_temp_receivers
  has_many :message_results, dependent: :destroy
  has_one :message_sender, dependent: :destroy
  has_one :message_content, :foreign_key => :id, :dependent => :destroy, inverse_of: :message
  has_one :message_picture, dependent: :destroy, inverse_of: :message
  accepts_nested_attributes_for :message_picture, reject_if: ->(attributes) { attributes.values_at(:picture, :picture_cache).all?(&:blank?) }
  accepts_nested_attributes_for :message_content, :allow_destroy => true, :update_only => true

  validate :must_be_deliverable, on: :dispatch

  def self.digits(phone)
    phone.to_s.gsub(/\D/, '')
  end

  def message_content
    super || build_message_content
  end

  # 요금이 발생하지 않았으면 nil
  def fee
    message_results.sum(&:fee).then { |sum| sum if sum.positive? }
  end

  # 저장하고 발송한다. 검증에 실패하면 발송하지 않고 false
  def dispatch(admin)
    # 푸시에는 이미지를 보내지 않는다.
    self.message_picture = nil if message_send_type_id == PUSH
    saved = transaction do
      save(context: :dispatch) && begin
        create_message_sender!(admin: admin)
        ids = push_user_ids | sms_user_ids
        if send_all.zero?
          MessageReceiver.insert_all!(ids.map { |id| { message_id: self.id, user_id: id } }) if ids.any?
          MessageTempReceiver.insert_all!(sms_temp_user_ids.map { |id| { message_id: self.id, temp_user_id: id } }) if sms_temp_user_ids.any?
        end
        true
      end
    end
    return false unless saved

    enqueue(MessagePushJob, push_user_ids, PUSH_CHUNK)
    enqueue(MessageSmsJob, sms_user_ids, SMS_CHUNK, sms_temp_user_ids)
    true
  end

  def recipient_count
    (push_user_ids | sms_user_ids).size + sms_temp_user_ids.size
  end

  private

  def candidates
    scope = User.where(branch_id: branch_id, enable: true)
    send_all.zero? ? scope.where(id: Array(user_ids_to_send)) : scope
  end

  def push_user_ids
    return [] if message_send_type_id == SMS

    @push_user_ids ||= UserDevice.where(user_id: candidates.select(:id), enable: true).distinct.pluck(:user_id)
  end

  # 푸시 가능하면 푸시로 보내는 형태에서는 푸시를 받는 회원을 제외한다.
  def sms_user_ids
    return [] if message_send_type_id == PUSH

    @sms_user_ids ||= sendable_ids(candidates.where.not(id: push_user_ids))
  end

  # 회원으로 등록하지 않은 상담자. 푸시는 받을 수 없다.
  def sms_temp_user_ids
    return [] if message_send_type_id == PUSH || !send_all.zero?

    @sms_temp_user_ids ||= begin
      user_phones = User.where(id: sms_user_ids).pluck(:phone).map { |phone| self.class.digits(phone) }
      sendable_ids(TempUser.where(branch_id: branch_id, enable: true, id: Array(temp_user_ids_to_send)), except: user_phones)
    end
  end

  # 전화번호가 있는 사람만, 같은 번호는 한 번만
  def sendable_ids(scope, except: [])
    scope.pluck(:id, :phone).map { |id, phone| [id, self.class.digits(phone)] }
         .select { |_, phone| phone.size > 6 && except.exclude?(phone) }.uniq(&:last).map(&:first)
  end

  def enqueue(job, user_ids, chunk, temp_user_ids = [])
    receivers = user_ids.map { |id| [:user, id] } + temp_user_ids.map { |id| [:temp_user, id] }
    method = receivers.size > chunk ? :perform_later : :perform_now
    receivers.each_slice(chunk) do |slice|
      ids = slice.group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
      job.public_send(method, self, ids[:user] || [], *([ids[:temp_user]] if ids[:temp_user]))
    end
  end

  def must_be_deliverable
    return if branch.nil?
    return errors.add(:base, I18n.t(:message_no_receiver)) if recipient_count.zero?

    errors.add(:base, I18n.t(:message_push_not_configured)) if push_user_ids.any? && !FcmClient.configured?
    validate_sms if sms_user_ids.any? || sms_temp_user_ids.any?
  end

  def validate_sms
    content = message_content.content
    errors.add(:base, I18n.t(:message_sms_not_configured)) unless AligoClient.configured?
    errors.add(:base, I18n.t(:message_branch_phone_empty)) if branch.phone.blank?
    errors.add(:base, I18n.t(:message_too_long, count: AligoClient::MAX_BYTES)) if AligoClient.bytesize(content) > AligoClient::MAX_BYTES
    return if MessageApi.test_mode?

    needed = MessageResult::FEES[AligoClient.message_type(content, picture: message_picture.present?)] * (sms_user_ids.size + sms_temp_user_ids.size)
    errors.add(:base, I18n.t(:message_point_short, needed: needed.to_s('F'), point: branch.point.to_s('F'))) if branch.point < needed
  end
end

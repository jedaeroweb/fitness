# 출입통제(IST) DB 의 사람 한 명씩을 다룬다. humake 의 IstUser.php 를 옮긴 것이다.
# 어느 지점의 서버인지는 db 가 정하므로 DataPersonXX 같은 지점별 클래스는 없다.
#
# data: { user_id:, user_name:, card_no:, transaction_date:, start_date:, end_date: } 날짜는 Date
class IstUser
  PERSON = 'Data_Person'.freeze
  CARDHOLDER = 'Data_Person_Cardholder'.freeze
  CONTROL = 'Comm_Control'.freeze
  PACKET = 'Comm_Send_Packet'.freeze

  EDITOR = { LastUpdateLoginID: 'admin', LastUpdateIP: '127.0.0.1' }.freeze
  EMPTY_PERSON = {
    CompanyID: 0, DepartmentID: 0, TitleID: 0,
    **%i[CompanyName DepartmentName TitleName PersonEmail PersonOfficeNo PersonHomeNo PersonMobileNo PersonSocialNo PersonCarNo
         PersonNationality PersonAddress PersonETC PersonMemo].index_with('')
  }.freeze
  CARD = {
    IDRFUSE: '1', IDPassword: '0000', IDType: '0', IDValidDateStartEnable: '1', IDValidDateEndEnable: '1', IDCreditEnable: '0', IDCredit: '0',
    IDModeEnable: '0', IDMode: '0', IDStop: '0', IDOutputEnable: '0', IDOutputID: '0', IDAccessLevel: '3', IDAccessModeLevel: '3', IDAccessPINLevel: '3',
    IDAntipassbackEnable: '0', IDAntipassbackMode: '0', IDAntipassbackLevel: '3', IDAntipassbackModeLevel: '3', IDArmDisarmLevel: '3', IDVisitorLevel: '3',
    IndiAccessRightUse: '0'
  }.freeze
  # 한 사람이 카드를 세 장까지 갖는다. 두 번째, 세 번째는 쓰지 않는 칸으로 만들어 둔다.
  SPARE_CARD = { IDRF: '', IDRFUSE: '0', IDAccessRightID1: '', IDStop: '1', IDValidDateStartEnable: '0', IDValidDateEndEnable: '0' }.freeze

  # devices: send_ip, dest_ip, device_id 가 있는 것들. 바뀐 내용을 이 장치들에 알린다.
  def initialize(db, devices:, access_right: '000')
    @db = db
    @devices = devices
    @access_right = access_right
  end

  def exists?(id)
    @db.count(PERSON, PersonID: id.to_s).positive?
  end

  def content(id)
    person = @db.find(PERSON, PersonID: id.to_s)
    card = @db.find(CARDHOLDER, PersonID: id.to_s, IDIndex: '1')
    person.merge(card.slice('IDRF', 'IDAccessRightID1', 'IDValidDateStart', 'IDValidDateEnd')) if person && card
  end

  # 등록한다. 이미 있으면 이름, 카드, 기간을 고친다.
  def insert(data)
    @db.transaction do
      save_person(data)
      save_card(data)
      notify_devices(data)
    end
    true
  end

  # 이름과 카드만 고친다. 없는 사람이면 아무것도 하지 않는다.
  def update(data)
    return true unless exists?(data[:user_id])

    @db.transaction do
      @db.update(PERSON, names(data), PersonID: data[:user_id].to_s)
      save_card(data)
      notify_devices(data)
    end
    true
  end

  # 어제까지로 바꿔서 들어올 수 없게 한다. 지우면 장치에 카드가 남으므로 기간을 끝낸다.
  def stop(data)
    data = data.merge(start_date: data[:start_date] || Date.current - 2, end_date: Date.current - 1)
    @db.transaction do
      exists?(data[:user_id]) ? @db.update(PERSON, { PersonExpirationDate: ymd(data[:end_date]) }, PersonID: data[:user_id].to_s) : save_person(data)
      save_card(data)
      notify_devices(data)
    end
    true
  end

  def delete(id)
    @db.transaction do
      @db.delete(PERSON, PersonID: id.to_s)
      @db.delete(CARDHOLDER, PersonID: id.to_s)
      @db.delete(PACKET, PacketData1: id.to_s)
    end
    true
  end

  private

  def save_person(data)
    dates = { PersonRegistrationDate: ymd(data[:transaction_date]), PersonExpirationDate: ymd(data[:end_date]) }
    if exists?(data[:user_id])
      @db.update(PERSON, { **names(data), **dates }, PersonID: data[:user_id].to_s)
    else
      @db.insert(PERSON, { PersonID: data[:user_id].to_s, **names(data), **EMPTY_PERSON, **dates, **EDITOR })
    end
  end

  def save_card(data)
    id = data[:user_id].to_s
    period = { IDValidDateStart: ymd(data[:start_date]), IDValidDateEnd: ymd(data[:end_date]) }
    if @db.count(CARDHOLDER, PersonID: id).zero?
      card = { PersonID: id, IDIndex: '1', IDRF: data[:card_no], IDAccessRightID1: @access_right, **CARD, **period, **EDITOR }
      @db.insert(CARDHOLDER, card)
      %w[2 3].each { |index| @db.insert(CARDHOLDER, card.merge(SPARE_CARD, IDIndex: index)) }
    elsif data[:start_date] && data[:end_date]
      @db.update(CARDHOLDER, { IDRF: data[:card_no], **period, IDValidDateStartEnable: '1', IDValidDateEndEnable: '1' }, PersonID: id, IDIndex: '1')
      %w[2 3].each { |index| @db.update(CARDHOLDER, period, PersonID: id, IDIndex: index) }
    else
      @db.update(CARDHOLDER, { IDRF: data[:card_no] }, PersonID: id, IDIndex: '1')
    end
  end

  # 통신 프로그램이 이 두 표를 보고 장치(ACU)에 보낸다.
  def notify_devices(data)
    @devices.each do |device|
      address = { SenderIPAddress: device.send_ip, DestIPAddress: device.dest_ip }
      if @db.count(CONTROL, address).positive?
        @db.update(CONTROL, { CommCommand: 'RSTART' }, DeviceID: device.device_id)
      else
        @db.insert(CONTROL, { **address, CommCommand: 'RSTART', DestPort: '', SystemWorkID: '1', DeviceID: device.device_id })
      end

      packet = { **address, DeviceID: device.device_id, PacketData1: data[:user_id].to_s }
      if @db.count(PACKET, packet).positive?
        @db.update(PACKET, { PacketResult: nil, PacketStatus: 'SW', PacketData2: data[:card_no] }, packet)
      else
        @db.insert(PACKET, { **packet, SystemWorkID: '1', PacketCommand: 'IDR1', PacketData2: data[:card_no], PacketStatus: 'SW' })
      end
    end
  end

  def names(data) = { PersonFirstName: data[:user_name].first(50), PersonLastName: data[:user_name].first(50) }

  def ymd(date) = date ? date.strftime('%Y%m%d') : ''
end

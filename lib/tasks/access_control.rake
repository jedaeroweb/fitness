namespace :access_control do
  controllers = lambda do |branch_id|
    list = AccessController.active.order(:id)
    list = list.where(branch_id: branch_id) if branch_id.present?
    puts '등록된 출입통제 서버가 없습니다.' if list.empty?
    list
  end

  desc '지점별 출입통제 서버 목록'
  task list: :environment do
    AccessController.includes(:branch, :devices).order(:branch_id, :id).each do |controller|
      devices = controller.devices.map { |device| "#{device.send_ip}>#{device.dest_ip}##{device.device_id}" }.join(' ')
      puts [controller.id, "지점 #{controller.branch_id} #{controller.branch.title}", "#{controller.host}:#{controller.port}/#{controller.database}",
            controller.enable? ? '사용' : '중지', devices, controller.last_synced_at&.to_fs(:db), controller.last_error].compact.join("\t")
    end
  end

  desc '등록: BRANCH_ID=1 DB_HOST=1.2.3.4 DB_USER=ist SEND_IP=192.168.0.2 DEST_IP=192.168.0.100 [DB_PORT DB_NAME DEVICE_ID ACCESS_RIGHT] rake access_control:add'
  task add: :environment do
    require 'io/console'
    # 비밀번호가 명령어 기록에 남지 않게 물어본다.
    password = ENV['DB_PASSWORD'].presence || $stdin.getpass('MSSQL 비밀번호: ')
    options = { port: ENV['DB_PORT'], database: ENV['DB_NAME'], access_right: ENV['ACCESS_RIGHT'] }.compact_blank
    device = { send_ip: ENV.fetch('SEND_IP'), dest_ip: ENV.fetch('DEST_IP'), device_id: ENV['DEVICE_ID'] }.compact_blank
    AccessController.transaction do
      controller = AccessController.create!(branch: Branch.find(ENV.fetch('BRANCH_ID')), host: ENV.fetch('DB_HOST'), username: ENV.fetch('DB_USER'), password: password, **options)
      controller.devices.create!(device)
      # 접속되지 않으면 등록하지 않는다.
      controller.connect { |ist| ist.exists?(0) }
      puts "#{controller.branch.title}: 등록했습니다(번호 #{controller.id})."
    end
  end

  desc '접속만 해 본다. 아무것도 바꾸지 않는다: rake "access_control:check[지점번호]"'
  task :check, [:branch_id] => :environment do |_, args|
    controllers.call(args[:branch_id]).each do |controller|
      controller.connect { |ist| ist.exists?(0) }
      puts "#{controller.branch.title} #{controller.host}: 정상"
    rescue MssqlClient::Error => e
      puts "#{controller.branch.title} #{controller.host}: 실패 #{e.message}"
    end
  end

  desc '회원 모두를 맞춘다. 매일 0시가 지나서 돌린다: rake "access_control:sync[지점번호]"'
  task :sync, [:branch_id] => :environment do |_, args|
    failed = controllers.call(args[:branch_id]).reject do |controller|
      puts "#{controller.branch.title} #{controller.host}: #{controller.sync_all}명"
      true
    rescue MssqlClient::Error => e
      warn "#{controller.branch.title} #{controller.host}: 실패 #{e.message}"
      false
    end
    exit 1 if failed.any?
  end
end

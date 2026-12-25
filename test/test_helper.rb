ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

# 테스트에서 올린 사진이 public/uploads 의 실제 사진과 섞이지 않게 임시 폴더를 쓴다.
CarrierWave.root = Dir.mktmpdir('fitness-uploads')
Minitest.after_run { FileUtils.rm_rf(CarrierWave.root) }

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # 동시에 도는 테스트가 서로의 사진을 세거나 지우지 않게 폴더를 나눈다.
    parallelize_setup { |worker| CarrierWave.root = File.join(CarrierWave.root, "worker-#{worker}") }

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end

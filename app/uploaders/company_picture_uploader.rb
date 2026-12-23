class CompanyPictureUploader < CarrierWave::Uploader::Base
  include CarrierWave::RMagick

  storage Rails.env.production? ? :fog : :file

  def size_range
    1.byte..10.megabytes
  end

  def store_dir
    dir = "#{model.class.to_s.underscore}/#{model.id}"
    Rails.env.production? ? dir : "uploads/#{dir}"
  end

  # 로고는 잘리면 안 되므로 비율을 지켜서 줄이기만 한다.
  version :small_thumb do
    process resize_to_limit: [200, 200]
  end

  def extension_allowlist
    %w[jpg jpeg gif png]
  end
end

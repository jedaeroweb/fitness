# MMS 첨부 이미지. 통신사에서 받을 수 있도록 작은 JPEG로 바꿔서 저장한다.
class MessagePictureUploader < CarrierWave::Uploader::Base
  include CarrierWave::RMagick

  MAX_SIDE = 1000
  MAX_BYTES = 300.kilobytes
  QUALITIES = [85, 70, 55, 40, 25].freeze

  storage Rails.env.production? ? :fog : :file

  process :convert_for_mms

  def size_range
    1.byte..10.megabytes
  end

  def store_dir
    dir = "#{model.class.to_s.underscore}/#{model.id}"
    Rails.env.production? ? dir : "uploads/#{dir}"
  end

  def extension_allowlist
    %w[jpg jpeg gif png]
  end

  def content_type_allowlist
    %w[image/jpeg image/gif image/png]
  end

  def filename
    'mms.jpg' if original_filename
  end

  def convert_for_mms
    path = current_path
    image = Magick::Image.read(path).first.auto_orient
    image = image.resize_to_fit(MAX_SIDE, MAX_SIDE) if [image.columns, image.rows].max > MAX_SIDE
    # 투명한 부분은 흰색으로 채운다.
    image = Magick::Image.new(image.columns, image.rows) { |options| options.background_color = 'white' }
                         .composite(image, 0, 0, Magick::OverCompositeOp)
    image.format = 'JPEG'
    image.strip!
    blob = nil
    QUALITIES.each do |quality|
      blob = image.to_blob { |options| options.quality = quality }
      break if blob.bytesize <= MAX_BYTES
    end
    File.binwrite(path, blob)
    file.content_type = 'image/jpeg'
  rescue Magick::ImageMagickError
    raise CarrierWave::ProcessingError, I18n.t(:message_picture_invalid)
  end
end

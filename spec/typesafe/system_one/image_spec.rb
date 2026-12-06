# frozen_string_literal: true

require 'spec_helper'
require 'tempfile'

RSpec.describe TypeSafe::SystemOne::Image do
  it 'serializes to the asset shape' do
    expect(described_class.new(data: 'abc', format: 'jpeg').to_h)
      .to eq(type: 'image', format: 'jpeg', data_base64: 'YWJj')
  end

  it 'rejects unsupported formats' do
    expect { described_class.new(data: 'abc', format: 'gif') }.to raise_error(ArgumentError)
  end

  it 'detects the format from the file extension' do
    Tempfile.create(['pic', '.JPG']) do |file|
      file.binmode.write("\xFF\xD8".b)
      file.flush
      image = described_class.from_file(file.path)
      expect(image.format).to eq('jpg')
      expect(image.data).to eq("\xFF\xD8".b)
    end
  end

  it 'does not print the image bytes in inspect' do
    expect(described_class.new(data: 'SECRETBYTES', format: 'png').inspect).not_to include('SECRETBYTES')
  end
end

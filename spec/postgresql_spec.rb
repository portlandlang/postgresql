# frozen_string_literal: true

RSpec.describe Postgresql do
  it "has a version number" do
    expect(Postgresql::VERSION).not_to be nil
  end
end

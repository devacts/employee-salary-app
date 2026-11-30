require "rails_helper"

RSpec.describe "seed name files" do
  %w[first_names.txt last_names.txt].each do |file_name|
    describe file_name do
      let(:path) { Rails.root.join("db/seeds/data", file_name) }

      it "SEED-02: lists about 200 unique names, one per line, in ASCII letters only" do
        expect(path).to exist

        names = path.readlines(chomp: true)

        expect(names.size).to be_between(180, 220)
        expect(names.grep_v(/\A[A-Za-z]+\z/)).to eq([])
        expect(names.map(&:downcase).tally.select { |_, count| count > 1 }).to eq({})
      end
    end
  end
end

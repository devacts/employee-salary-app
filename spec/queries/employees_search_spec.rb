require "rails_helper"

RSpec.describe "EmployeesSearch" do
  def search(params = {})
    EmployeesSearch.new(params.stringify_keys).call
  end

  def found(params = {})
    search(params).employees.to_a
  end

  # The names of the parameters reported as invalid.
  def invalid_params(params)
    search(params)
    raise "expected #{params.inspect} to be invalid"
  rescue EmployeesSearch::InvalidParams => e
    expect(e.details.values).to all(be_present)
    e.details.keys
  end

  def employee(first_name, last_name, **attributes)
    create(:employee, first_name: first_name, last_name: last_name, **attributes)
  end

  describe "pagination" do
    it "EMP-LIST-01: returns page 1 of 25 by default, sorted by last name then first name" do
      ben = employee("Ben", "Rao")
      zoe = employee("Zoe", "Adams")
      asha = employee("Asha", "Rao")

      result = search

      expect(result.employees.to_a).to eq([ zoe, asha, ben ])
      expect(result).to have_attributes(page: 1, per_page: 25, total_count: 3, total_pages: 1)
    end

    it "EMP-LIST-01: returns the requested page with the totals" do
      adams, brown, clark = %w[Adams Brown Clark].map { |last_name| employee("Asha", last_name) }

      first = search(per_page: "2")
      second = search(per_page: "2", page: "2")

      expect(first.employees.to_a).to eq([ adams, brown ])
      expect(second.employees.to_a).to eq([ clark ])
      expect(second).to have_attributes(page: 2, per_page: 2, total_count: 3, total_pages: 2)
    end

    it "EMP-LIST-01: returns an empty page beyond the last one" do
      create(:employee)

      result = search(page: "2")

      expect(result.employees.to_a).to be_empty
      expect(result).to have_attributes(page: 2, total_count: 1, total_pages: 1)
    end

    it "EMP-LIST-01: returns an empty page for a page number too large for the database" do
      create(:employee)

      result = search(page: "99999999999999999999")

      expect(result.employees.to_a).to be_empty
      expect(result.total_count).to eq(1)
    end

    it "EMP-LIST-01: reports no pages when nothing matches" do
      expect(search).to have_attributes(page: 1, total_count: 0, total_pages: 0)
    end
  end

  describe "sorting" do
    it "EMP-LIST-01: breaks ties by id, so pages neither overlap nor skip" do
      # Job titles and salaries run against id order, so an index scan can't pass by accident.
      tied = [
        [ "Software Engineer", "3000.00" ], [ "QA Engineer", "2000.00" ], [ "Account Executive", "1000.00" ]
      ].map { |job_title, salary| create(:employee, job_title: job_title, salary: salary) }

      %w[country_code -country_code].each do |sort|
        pages = (1..3).map { |page| found(sort: sort, status: "all", per_page: "1", page: page.to_s) }

        expect(pages.flatten).to eq(tied), "sort=#{sort}"
      end
    end

    describe "by each allowed field" do
      let!(:adams) do
        employee("Carol", "Adams", hire_date: Date.new(2020, 1, 1), job_title: "QA Engineer", country_code: "US")
      end
      let!(:brown) do
        employee("Alice", "Brown", hire_date: Date.new(2022, 1, 1), job_title: "Account Executive", country_code: "DE")
      end
      let!(:clark) do
        employee("Bob", "Clark", hire_date: Date.new(2018, 1, 1), job_title: "Software Engineer", country_code: "IN")
      end

      {
        "last_name" => %i[adams brown clark],
        "first_name" => %i[brown clark adams],
        "hire_date" => %i[clark adams brown],
        "job_title" => %i[brown adams clark],
        "country_code" => %i[brown clark adams]
      }.each do |field, order|
        it "EMP-LIST-01: sorts by #{field} ascending, and descending with a - prefix" do
          expected = order.map { |name| public_send(name) }

          expect(found(sort: field)).to eq(expected)
          expect(found(sort: "-#{field}")).to eq(expected.reverse)
        end
      end

      it "EMP-LIST-01: allows a repeated field" do
        expect(found(sort: "first_name,first_name")).to eq([ brown, clark, adams ])
      end
    end

    it "EMP-LIST-01: applies several fields in order, each with its own direction" do
      older_engineer = create(:employee, job_title: "QA Engineer", hire_date: Date.new(2019, 1, 1))
      newer_engineer = create(:employee, job_title: "QA Engineer", hire_date: Date.new(2023, 1, 1))
      executive = create(:employee, job_title: "Account Executive", hire_date: Date.new(2021, 1, 1))

      expect(found(sort: "job_title,-hire_date")).to eq([ executive, newer_engineer, older_engineer ])
    end

    it "EMP-LIST-01: ignores case when sorting by name" do
      # In both columns, binary order would put the lowercase value after the capitalised ones.
      zhang = employee("Ben", "Zhang")
      de_souza = employee("Carl", "de Souza")
      adams = employee("asha", "Adams")

      expect(found).to eq([ adams, de_souza, zhang ])
      expect(found(sort: "first_name")).to eq([ adams, zhang, de_souza ])
    end

    it "EMP-LIST-09: sorts by salary amount within a country, in both directions" do
      high = create(:employee, salary: "25000.00")
      low = create(:employee, salary: "900.00")
      middle = create(:employee, salary: "1000.00")
      create(:employee, country_code: "US", salary: "1.00")

      expect(found(sort: "salary", country_code: "IN")).to eq([ low, middle, high ])
      expect(found(sort: "-salary", country_code: "IN")).to eq([ high, middle, low ])
    end

    [ "salary", "-salary", "last_name,salary" ].each do |sort|
      it "EMP-LIST-09: rejects sort=#{sort} without a country" do
        expect(invalid_params(sort: sort)).to eq([ "sort" ])
      end
    end
  end

  describe "salary sort with an invalid country" do
    it "EMP-LIST-09: reports only country_code" do
      expect(invalid_params(sort: "salary", country_code: "ZZ")).to eq([ "country_code" ])
    end
  end

  describe "q" do
    let!(:asha) { employee("Asha", "Rao", email: "ar@example.com") }
    let!(:ben) { employee("Ben", "Fernandes", email: "payroll.ben@example.com") }

    {
      "first name" => [ "SH", :asha ],
      "last name" => [ "nAnD", :ben ],
      "email" => [ "PAYROLL", :ben ],
      "full name" => [ "asha rao", :asha ],
      "part of the full name" => [ "HA RA", :asha ]
    }.each do |field, (q, match)|
      it "EMP-LIST-02: matches a substring of the #{field}, ignoring case" do
        expect(found(q: q)).to eq([ public_send(match) ])
      end
    end

    it "EMP-LIST-02: returns nothing when no field matches" do
      expect(found(q: "rao asha")).to be_empty
    end

    it "EMP-LIST-02: strips surrounding spaces" do
      expect(found(q: "  asha  ")).to eq([ asha ])
    end

    [ "%", "_", "\\" ].each do |character|
      it "EMP-LIST-02: treats #{character} literally" do
        literal = employee("Cara", "Lee#{character}Park", email: "cara@example.com")
        employee("Dev", "LeeXPark", email: "dev@example.com")

        expect(found(q: "Lee#{character}Park")).to eq([ literal ])
        expect(found(q: character)).to eq([ literal ])
      end
    end
  end

  describe "filters" do
    it "EMP-LIST-03: returns only employees of the country" do
      indian = create(:employee, country_code: "IN")
      create(:employee, country_code: "US")

      expect(found(country_code: "IN")).to eq([ indian ])
    end

    it "EMP-LIST-03: accepts a lowercase country code" do
      indian = create(:employee, country_code: "IN")
      create(:employee, country_code: "US")

      expect(found(country_code: "in")).to eq([ indian ])
    end

    it "EMP-LIST-04: combines country, job title, status and q with AND" do
      wanted = { country_code: "IN", job_title: "QA Engineer", first_name: "Asha" }
      match = create(:employee, :terminated, **wanted)
      create(:employee, :terminated, **wanted, country_code: "US")
      create(:employee, :terminated, **wanted, job_title: "Product Manager")
      create(:employee, :terminated, **wanted, first_name: "Ben", email: "ben@example.com")
      create(:employee, **wanted)

      result = search(country_code: "IN", job_title: "QA Engineer", status: "terminated", q: "asha")

      expect(result.employees.to_a).to eq([ match ])
      expect(result.total_count).to eq(1)
    end

    describe "status" do
      let!(:active) { employee("Asha", "Adams") }
      let!(:terminated) { employee("Ben", "Brown", status: "terminated", terminated_on: Date.new(2024, 1, 31)) }

      it "EMP-LIST-05: returns only active employees by default" do
        expect(found).to eq([ active ])
      end

      it "EMP-LIST-05: returns only active employees for status=active" do
        expect(found(status: "active")).to eq([ active ])
      end

      it "EMP-LIST-05: returns only terminated employees for status=terminated" do
        expect(found(status: "terminated")).to eq([ terminated ])
      end

      it "EMP-LIST-05: returns everyone for status=all" do
        expect(found(status: "all")).to eq([ active, terminated ])
      end
    end

    it "EMP-LIST-01: treats blank parameters as absent" do
      active = create(:employee)
      create(:employee, :terminated)
      blank = %w[q country_code job_title status page per_page sort].index_with("")

      result = search(blank.merge("q" => "   "))

      expect(result.employees.to_a).to eq([ active ])
      expect(result).to have_attributes(page: 1, per_page: 25)
    end

    it "EMP-LIST-09: treats a blank country as no country for a salary sort" do
      expect(invalid_params(sort: "salary", country_code: "")).to eq([ "sort" ])
    end
  end

  describe "per_page" do
    { "1" => 1, "100" => 100, "101" => 100, "500" => 100, "99999999999999999999" => 100 }.each do |input, per_page|
      it "EMP-LIST-06: uses #{per_page} for per_page=#{input}" do
        expect(search(per_page: input).per_page).to eq(per_page)
      end
    end
  end

  describe "invalid parameters" do
    {
      "country_code" => [ "ZZ", "IND" ],
      "job_title" => [ "CEO" ],
      "status" => [ "on_leave" ],
      "page" => [ "0", "-1", "abc", "1.5", "1abc" ],
      "per_page" => [ "0", "-1", "abc", "2.5" ],
      "sort" => [
        "email", "salary_minor", "last_name; DROP TABLE employees", "last_name,,first_name", "last_name,",
        "--hire_date", "-"
      ]
    }.each do |name, values|
      values.each do |value|
        it "api.md §3.1: rejects #{name}=#{value.inspect}" do
          expect(invalid_params(name => value)).to eq([ name ])
        end
      end
    end

    {
      "q" => [ "asha" ],
      "country_code" => [ "IN" ],
      "status" => { "is" => "active" },
      "page" => [ "1" ],
      "sort" => [ "last_name" ]
    }.each do |name, value|
      it "api.md §3.1: rejects a non-string #{name}" do
        expect(invalid_params(name => value)).to eq([ name ])
      end
    end

    it "api.md §3.1: reports every invalid parameter together" do
      expect(invalid_params(page: "0", status: "on_leave", sort: "email"))
        .to contain_exactly("page", "status", "sort")
    end
  end
end

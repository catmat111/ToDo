require "test_helper"

module Contacts
  class LinkedinConnectionsTest < ActiveSupport::TestCase
    setup do
      @user = users(:one)
      @csv = file_fixture("linkedin_connections.csv").read
    end

    test "reads the export, skipping LinkedIn's notes, and flags recruiters" do
      connections = LinkedinConnections.parse(@csv)
      assert_equal [ "Ana Silva", "João Costa", "Marta Reis" ], connections.map(&:name)
      assert_equal [ true, false, true ], connections.map(&:recruiter?)
      assert_equal "ana@bee.pt", connections.first.email
    end

    test "creates contacts with role, company and profile, without duplicates" do
      @user.companies.create!(name: "Bee Engineering")
      connections = LinkedinConnections.parse(@csv).select(&:recruiter?)

      summary = LinkedinConnections.import(@user, connections)
      assert_equal 2, summary.created
      ana = @user.contacts.find_by(name: "Ana Silva")
      assert_equal [ "IT Recruiter", "Bee Engineering", "https://www.linkedin.com/in/anasilva", "ana@bee.pt" ],
                   [ ana.role, ana.company.name, ana.linkedin_url, ana.email ]
      assert_match "20 Oct 2026", ana.notes
      assert_equal 1, @user.companies.where(name: "Bee Engineering").count # reused
      assert @user.companies.exists?(name: "Randstad") # created

      again = LinkedinConnections.import(@user, connections)
      assert_equal [ 0, 2 ], [ again.created, again.skipped ]
    end

    test "rejects a file that isn't the connections export" do
      assert_raises(ArgumentError) { LinkedinConnections.parse("Job Title,Company Name\nDev,ACME\n") }
    end
  end
end

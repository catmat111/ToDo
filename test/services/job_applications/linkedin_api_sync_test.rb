require "test_helper"

class JobApplications::LinkedinApiSyncTest < ActiveSupport::TestCase
  FakeClient = Struct.new(:rows) do
    def job_applications = rows
  end

  setup { @user = users(:one) }

  test "brings in Easy Apply applications, whatever the field names look like, once" do
    rows = [
      { "Application Date" => "10/20/26, 4:31 PM", "Company Name" => "Bee Engineering", "Job Title" => "Junior Developer",
        "Job Url" => "https://www.linkedin.com/jobs/view/4100000001", "Contact Email" => "rh@bee.pt" },
      { "applicationDate" => "10/21/26, 9:05 AM", "companyName" => "ACME", "jobTitle" => "Data Analyst",
        "jobUrl" => "https://www.linkedin.com/jobs/view/4100000002" }
    ]

    summary = JobApplications::LinkedinApiSync.call(@user, client: FakeClient.new(rows))
    assert_equal 2, summary.created
    applications = @user.job_applications.order(:id).last(2)
    assert_equal [ "Junior Developer", "Data Analyst" ], applications.map(&:title)
    assert applications.all?(&:applied?)
    assert_equal Date.new(2026, 10, 20), applications.first.applied_at.to_date
    assert_equal "rh@bee.pt", applications.first.contact&.email

    again = JobApplications::LinkedinApiSync.call(@user, client: FakeClient.new(rows))
    assert_equal [ 0, 2 ], [ again.created, again.skipped ]
  end
end

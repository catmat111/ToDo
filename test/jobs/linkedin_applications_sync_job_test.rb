require "test_helper"

class LinkedinApplicationsSyncJobTest < ActiveJob::TestCase
  setup do
    @user = users(:one)
    @user.update!(linkedin_token: "tok")
  end

  teardown { LinkedinPortabilityClient.fake_transport = nil }

  def respond(status, items = [])
    body = { paging: { links: [] }, elements: [ { snapshotDomain: "JOB_APPLICATIONS", snapshotData: items } ] }.to_json
    LinkedinPortabilityClient.fake_transport = ->(*) { LinkedinPortabilityClient::Response.new(status: status, body: body) }
  end

  test "notifies about new applications from LinkedIn" do
    respond(200, [ { "Application Date" => "10/20/26, 4:31 PM", "Company Name" => "ACME", "Job Title" => "Dev",
                     "Job Url" => "https://www.linkedin.com/jobs/view/4100000003" } ])
    assert_difference -> { @user.notifications.count }, 1 do
      LinkedinApplicationsSyncJob.perform_now
    end
    assert_equal "1 candidatura nova do LinkedIn", @user.notifications.last.title

    assert_no_difference -> { @user.notifications.count } do
      LinkedinApplicationsSyncJob.perform_now # nothing new
    end
  end

  test "an expired token is reported once a week, not every day" do
    respond(401)
    assert_difference -> { @user.notifications.count }, 1 do
      2.times { LinkedinApplicationsSyncJob.perform_now }
    end
    assert_equal "Ligação ao LinkedIn expirou", @user.notifications.last.title
  end

  test "the messages run reads only the inbox, stamps it and refreshes the contacts page" do
    domains = []
    LinkedinPortabilityClient.fake_transport = lambda do |_request, uri|
      domains << URI.decode_www_form(uri.query).to_h["domain"]
      LinkedinPortabilityClient::Response.new(status: 200, body: { paging: { links: [] }, elements: [ { snapshotData: [] } ] }.to_json)
    end
    assert_turbo_stream_broadcasts([ @user, :contacts ]) do
      LinkedinApplicationsSyncJob.perform_now("messages", @user.id)
    end
    assert_equal [ "INBOX" ], domains.uniq
    assert_in_delta Time.current, @user.reload.linkedin_messages_synced_at, 5
  end
end

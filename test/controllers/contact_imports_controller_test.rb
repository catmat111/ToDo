require "test_helper"

class ContactImportsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
  end

  test "upload, preview with recruiters ticked, then import the chosen ones" do
    get new_contact_import_path
    assert_response :success

    post contact_import_path, params: { file: fixture_file_upload("linkedin_connections.csv", "text/csv") }
    assert_response :success
    assert_select "input[name='rows[]'][checked]", 2
    assert_select "input[name='rows[]']", 3
    assert_select "input[type=hidden][name=csv]"

    csv = file_fixture("linkedin_connections.csv").read
    assert_difference -> { users(:one).contacts.count }, 1 do
      post contact_import_path, params: { csv: csv, rows: [ "0" ] }
    end
    assert_redirected_to contacts_path
    assert_equal "1 contacto criado.", flash[:notice]
    assert_equal "Ana Silva", users(:one).contacts.last.name
  end

  test "a wrong file is refused with a message" do
    post contact_import_path, params: { file: Rack::Test::UploadedFile.new(StringIO.new("a,b\n1,2\n"), "text/csv", original_filename: "x.csv") }
    assert_redirected_to new_contact_import_path
    assert_match "Connections.csv", flash[:alert]
  end

  test "EU members: save a token, then fetch connections straight from LinkedIn" do
    patch token_contact_import_path, params: { linkedin_token: "tok-123" }
    assert_equal "tok-123", users(:one).reload.linkedin_token

    body = { paging: { links: [] }, elements: [ { snapshotDomain: "CONNECTIONS", snapshotData: [
      { "First Name" => "Ana", "Last Name" => "Silva", "URL" => "https://www.linkedin.com/in/anasilva", "Company" => "Bee", "Position" => "IT Recruiter", "Connected On" => "20 Oct 2026" },
      { "First Name" => "João", "Last Name" => "Costa", "URL" => "https://www.linkedin.com/in/jcosta", "Company" => "ACME", "Position" => "Developer", "Connected On" => "19 Oct 2026" }
    ] } ] }.to_json
    LinkedinPortabilityClient.fake_transport = ->(*) { LinkedinPortabilityClient::Response.new(status: 200, body: body) }

    post contact_import_path, params: { source: "linkedin_api" }
    assert_response :success
    assert_select "input[name='rows[]'][checked]", 1
    assert_select ".ci-name", text: "Ana Silva"

    delete token_contact_import_path
    assert_nil users(:one).reload.linkedin_token
  ensure
    LinkedinPortabilityClient.fake_transport = nil
  end

  test "an expired token is explained" do
    users(:one).update!(linkedin_token: "old")
    LinkedinPortabilityClient.fake_transport = ->(*) { LinkedinPortabilityClient::Response.new(status: 401, body: "{}") }
    post contact_import_path, params: { source: "linkedin_api" }
    assert_redirected_to new_contact_import_path
    assert_match "expirou", flash[:alert]
  ensure
    LinkedinPortabilityClient.fake_transport = nil
  end

  test "the applications page fetches from LinkedIn with the same token" do
    users(:one).update!(linkedin_token: "tok")
    body = { paging: { links: [] }, elements: [ { snapshotDomain: "JOB_APPLICATIONS", snapshotData: [
      { "Application Date" => "10/20/26, 4:31 PM", "Company Name" => "ACME", "Job Title" => "Dev", "Job Url" => "https://www.linkedin.com/jobs/view/4100000004" }
    ] } ] }.to_json
    LinkedinPortabilityClient.fake_transport = ->(*) { LinkedinPortabilityClient::Response.new(status: 200, body: body) }

    get new_linkedin_import_path
    assert_select "form[action=?] input[name=source][value=linkedin_api]", linkedin_import_path

    assert_difference -> { users(:one).job_applications.count }, 1 do
      post linkedin_import_path, params: { source: "linkedin_api" }
    end
    assert_response :success
  ensure
    LinkedinPortabilityClient.fake_transport = nil
  end

  test "the contacts page shows recruiters who wrote, waiting ones first" do
    user = users(:one)
    user.update!(linkedin_token: "tok")
    ana = user.contacts.create!(name: "Ana Silva", linkedin_url: "https://www.linkedin.com/in/anasilva")
    body = { paging: { links: [] }, elements: [ { snapshotDomain: "INBOX", snapshotData: [
      { "CONVERSATION ID" => "c1", "FROM" => "Ana Silva", "SENDER PROFILE URL" => "https://www.linkedin.com/in/anasilva",
        "DATE" => 1.day.ago.utc.to_s, "CONTENT" => "Tenho uma vaga para ti" }
    ] } ] }.to_json
    LinkedinPortabilityClient.fake_transport = ->(*) { LinkedinPortabilityClient::Response.new(status: 200, body: body) }

    post linkedin_messages_contacts_path
    assert_redirected_to contacts_path
    assert_match "1 recrutador espera a tua resposta", flash[:notice]
    assert ana.reload.awaiting_reply?

    get contacts_path
    assert_select ".contact-msg--waiting .contact-msg__name", "Ana Silva"
    assert_select ".contact-msg__text", /Tenho uma vaga para ti/
  ensure
    LinkedinPortabilityClient.fake_transport = nil
  end
end

require "test_helper"

class CompaniesContactsTest < ActionDispatch::IntegrationTest
  setup do
    @ana = users(:one)
    sign_in_as @ana
  end

  test "an application's company name links it to a company, reusing it case-insensitively" do
    first = create_job_application(@ana, company_name: "ACME")
    second = create_job_application(@ana, company_name: "acme")
    assert_equal first.company, second.company
    assert_equal 1, @ana.companies.count
  end

  test "company pages are private" do
    company = users(:two).companies.create!(name: "Outra")
    get company_path(company)
    assert_response :not_found
  end

  test "creating a contact ignores another user's company" do
    other = users(:two).companies.create!(name: "Outra")
    post contacts_path, params: { contact: { name: "Rita", company_id: other.id } }
    assert_nil @ana.contacts.last.company
  end

  test "an application can't use another user's contact" do
    application = create_job_application(@ana)
    contact = users(:two).contacts.create!(name: "Rui")
    patch job_application_path(application), params: { job_application: { contact_id: contact.id } }
    assert_nil application.reload.contact
  end

  test "follow-up creates a task linked to the application" do
    application = create_job_application(@ana)
    contact = @ana.contacts.create!(name: "Rita Sousa", email: "rita@acme.pt")
    assert_difference -> { @ana.tasks.count } => 1 do
      post follow_up_contact_path(contact, job_application_id: application.id)
    end
    task = @ana.tasks.last
    assert_match "Rita Sousa", task.title
    assert_equal application, task.job_application
    assert_redirected_to edit_task_path(task)
  end

  test "opening contacts reads the LinkedIn inbox again in the background when it's stale" do
    @ana.update!(linkedin_token: "tok", linkedin_messages_synced_at: 1.hour.ago)
    assert_enqueued_with(job: LinkedinApplicationsSyncJob, args: [ "messages", @ana.id ]) { get contacts_path }

    @ana.update!(linkedin_messages_synced_at: 2.minutes.ago)
    assert_no_enqueued_jobs(only: LinkedinApplicationsSyncJob) { get contacts_path }
    assert_match "Mensagens do LinkedIn lidas há", response.body
  end

  test "«Concluído» takes a message off the ones waiting for an answer, only for its owner" do
    contact = @ana.contacts.create!(name: "Rui Lopes", awaiting_reply: true, last_message_at: 1.hour.ago, last_message_excerpt: "Obrigado!")
    get contacts_path
    assert_select "form[action='#{dismiss_reply_contact_path(contact)}']"

    patch dismiss_reply_contact_path(contact)
    assert_redirected_to contacts_path
    assert_not contact.reload.awaiting_reply?
    assert contact.reply_dismissed?

    other = users(:two).contacts.create!(name: "Outra", awaiting_reply: true)
    patch dismiss_reply_contact_path(other)
    assert_response :not_found
    assert other.reload.awaiting_reply?
  end

  test "a contact waiting for an answer shows among the messages however old" do
    @ana.contacts.create!(name: "Rui Antigo", awaiting_reply: true, last_message_at: 80.days.ago, last_message_excerpt: "Ainda interessada?")
    @ana.contacts.create!(name: "Marta Antiga", last_message_at: 80.days.ago, last_message_excerpt: "Obrigada!", last_message_from_me: true)
    get contacts_path
    assert_select ".contact-msg", text: /Rui Antigo/
    assert_select ".contact-msg", text: /Marta Antiga/, count: 0
  end
end

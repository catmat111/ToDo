class ContactsController < ApplicationController
  before_action :set_contact, only: %i[edit update destroy follow_up dismiss_reply]

  def index
    @contacts = Current.user.contacts.includes(:company).alphabetical
    # Recruiters who wrote on LinkedIn lately; ones waiting for an answer however old.
    contacts = Current.user.contacts
    @messaged = contacts.where(last_message_at: 60.days.ago..).or(contacts.where(awaiting_reply: true))
                        .includes(:company).order(awaiting_reply: :desc, last_message_at: :desc).limit(12).to_a
    refresh_linkedin_messages
  end

  # Reads the LinkedIn inbox (EU portability API) and marks who wrote to me.
  def linkedin_messages
    return redirect_to(new_contact_import_path, alert: "Liga primeiro o LinkedIn (token).") if Current.user.linkedin_token.blank?
    waiting = Contacts::LinkedinMessagesSync.call(Current.user)
    total = Current.user.contacts.where(awaiting_reply: true).count
    redirect_to contacts_path, notice: total.zero? ? "Mensagens lidas: ninguém à espera de resposta." :
      "#{total == 1 ? "1 recrutador espera" : "#{total} recrutadores esperam"} a tua resposta#{" (#{waiting.size} novo#{"s" unless waiting.one?})" if waiting.any?}."
  rescue LinkedinPortabilityClient::Error => e
    redirect_to contacts_path, alert: "LinkedIn: #{e.message}."
  end

  def dismiss_reply
    @contact.dismiss_reply!
    redirect_to contacts_path, notice: "Mensagem de #{@contact.name} marcada como concluída."
  end

  # Inbox read more than this long ago is read again, in the background, on opening the page.
  MESSAGES_STALE_AFTER = 10.minutes

  def new
    @contact = Current.user.contacts.new(company: own_company(params[:company_id]))
  end

  def create
    @contact = Current.user.contacts.new(contact_params)
    if @contact.save
      redirect_to(@contact.company || contacts_path, notice: "Contacto criado.")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @contact.update(contact_params)
      redirect_to(@contact.company || contacts_path, notice: "Contacto atualizado.")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @contact.destroy!
    redirect_back_or_to contacts_path, notice: "Contacto eliminado.", status: :see_other
  end

  # "Enviar follow-up": a task (due in 2 days) reminding who to write to.
  def follow_up
    application = Current.user.job_applications.find_by(id: params[:job_application_id])
    task = Current.user.tasks.create!(
      title: "Follow-up com #{@contact.name}#{" — #{application.title}" if application}".truncate(200),
      description: [ ("Email: #{@contact.email}" if @contact.email), ("Telefone: #{@contact.phone}" if @contact.phone) ].compact.join("\n"),
      task_type: "job", job_application: application, due_at: 2.days.from_now.change(hour: 10)
    )
    redirect_to edit_task_path(task), notice: "Tarefa de follow-up criada — ajusta a data se precisares."
  end

  private
    # The page subscribes to (user, :contacts) and refreshes when the job is done.
    def refresh_linkedin_messages
      user = Current.user
      return if user.linkedin_token.blank?
      return if user.linkedin_messages_synced_at&.after?(MESSAGES_STALE_AFTER.ago)
      LinkedinApplicationsSyncJob.perform_later("messages", user.id)
    end

    def set_contact
      @contact = Current.user.contacts.find(params[:id])
    end

    def own_company(id)
      Current.user.companies.find_by(id: id)
    end

    # company_id is only accepted if it is one of the user's companies.
    def contact_params
      attrs = params.expect(contact: [ :name, :role, :email, :phone, :linkedin_url, :notes, :company_id ])
      attrs[:company_id] = own_company(attrs[:company_id])&.id if attrs.key?(:company_id)
      attrs
    end
end

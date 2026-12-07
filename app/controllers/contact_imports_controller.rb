# Contacts from LinkedIn: the "Connections.csv" export, or — for EU/EEA members — the
# Member Data Portability API with a token the user generates (LinkedinPortabilityClient).
# Either way: preview (recruiters ticked) → import. The preview posts the CSV text back in
# one hidden field plus the ticked row numbers, so nothing is stored between the steps.
class ContactImportsController < ApplicationController
  MAX_BYTES = 5.megabytes

  def new
  end

  def create
    if params[:source] == "linkedin_api"
      fetch_from_api
    elsif params[:file].present?
      preview
    elsif params[:csv].present?
      import
    else
      redirect_to new_contact_import_path, alert: "Escolhe o ficheiro Connections.csv."
    end
  end

  # Saves the portability API token (encrypted).
  def token
    token = params[:linkedin_token].to_s.strip
    return redirect_to(new_contact_import_path, alert: "Cola o token gerado no LinkedIn.") if token.blank?
    Current.user.update!(linkedin_token: token)
    redirect_to new_contact_import_path, notice: "Token guardado. Já podes buscar as conexões."
  end

  def forget_token
    Current.user.update!(linkedin_token: nil)
    redirect_to new_contact_import_path, notice: "Token removido.", status: :see_other
  end

  private
    def fetch_from_api
      token = Current.user.linkedin_token
      return redirect_to(new_contact_import_path, alert: "Guarda primeiro o token do LinkedIn.") if token.blank?

      rows = LinkedinPortabilityClient.new(token).connections
      return redirect_to(new_contact_import_path, alert: "O LinkedIn não devolveu conexões (ainda). Se acabaste de gerar o token, tenta daqui a umas horas.") if rows.empty?

      @csv = Contacts::LinkedinConnections.csv_from_api(rows)
      @connections = Contacts::LinkedinConnections.parse(@csv)
      @recruiters, @others = @connections.partition(&:recruiter?)
      render :preview
    rescue LinkedinPortabilityClient::Error => e
      redirect_to new_contact_import_path, alert: "LinkedIn: #{e.message}."
    end

    def preview
      file = params[:file]
      return redirect_to(new_contact_import_path, alert: "O ficheiro é demasiado grande.") if file.size > MAX_BYTES
      @csv = Contacts::LinkedinConnections.text(file.read)
      @connections = Contacts::LinkedinConnections.parse(@csv)
      @recruiters, @others = @connections.partition(&:recruiter?)
      render :preview
    rescue ArgumentError => e
      redirect_to new_contact_import_path, alert: "Não foi possível ler: #{e.message}."
    end

    def import
      chosen = Array(params[:rows]).map(&:to_i).to_set
      connections = Contacts::LinkedinConnections.parse(params[:csv].to_s.first(MAX_BYTES)).select { |c| chosen.include?(c.index) }
      return redirect_to(new_contact_import_path, alert: "Não escolheste nenhuma conexão.") if connections.empty?

      summary = Contacts::LinkedinConnections.import(Current.user, connections)
      parts = [ "#{summary.created} #{summary.created == 1 ? "contacto criado" : "contactos criados"}" ]
      parts << "#{summary.skipped} já existia#{"m" unless summary.skipped == 1}" if summary.skipped.positive?
      parts << "#{summary.failed} com erro" if summary.failed.positive?
      redirect_to contacts_path, notice: "#{parts.join(", ")}."
    rescue ArgumentError => e
      redirect_to new_contact_import_path, alert: "Não foi possível ler: #{e.message}."
    end
end

require "csv"

module Contacts
  # Reads "Connections.csv" from LinkedIn's official data export (Settings → Data privacy →
  # Get a copy of your data → Connections) and turns the chosen rows into contacts.
  # LinkedIn's API doesn't give personal apps your connections, and scraping breaks its
  # terms — so the user downloads the file herself; the app never touches the account.
  #
  #   connections = Contacts::LinkedinConnections.parse(csv_text)  # recruiters flagged
  #   Contacts::LinkedinConnections.import(user, connections.values_at(0, 3))
  #   # => #<Summary created=2 skipped=0 failed=0>
  class LinkedinConnections
    Connection = Data.define(:index, :name, :url, :email, :company, :position, :connected_on) do
      # Recruiters, talent acquisition, HR, headhunters… judged from the job title.
      def recruiter?
        Tasks::Chat.normalize(position).match?(RECRUITER)
      end
    end
    Summary = Struct.new(:created, :skipped, :failed, keyword_init: true)

    RECRUITER = /recrut|recruit|talent|sourc(er|ing)|headhunt|\bhr\b|\brh\b|human\sresources|recursos\shumanos|
                 people\s(partner|ops|operations|&|and)|aquisicao\sde\stalento|acquisition|staffing|hiring|
                 \bselecao\b|selection|executive\ssearch|\bta\b/x

    # Header names (English and Portuguese exports).
    COLUMNS = {
      first_name: [ "First Name", "Nome", "Nome próprio" ],
      last_name: [ "Last Name", "Apelido", "Sobrenome" ],
      url: [ "URL", "Url" ],
      email: [ "Email Address", "Endereço de e-mail", "Endereço de email", "E-mail" ],
      company: [ "Company", "Empresa" ],
      position: [ "Position", "Cargo" ],
      connected_on: [ "Connected On", "Ligado em", "Conectado em", "Data da conexão" ]
    }.freeze
    MAX_ROWS = 3000

    # The API's snapshot rows (same keys as the CSV) as CSV text, so both sources share
    # the preview and import steps.
    def self.csv_from_api(rows)
      headers = COLUMNS.values.map(&:first)
      CSV.generate do |csv|
        csv << headers
        rows.each { |row| csv << COLUMNS.values.map { |names| names.lazy.map { |h| row[h] }.find(&:present?) } }
      end
    end

    # LinkedIn puts a few "Notes:" lines before the header; start at the header line.
    # The uploaded bytes as UTF-8 text (LinkedIn sends UTF-8; older Excel saves Latin-1),
    # without a byte-order mark.
    def self.text(raw)
      text = raw.to_s.dup.force_encoding("UTF-8")
      text = text.encode("UTF-8", "ISO-8859-1") unless text.valid_encoding?
      text.delete_prefix("\u{FEFF}")
    end

    def self.parse(raw)
      lines = text(raw).lines
      start = lines.index { |line| line.include?("URL") && COLUMNS[:first_name].any? { |h| line.include?(h) } }
      raise ArgumentError, "o ficheiro não parece ser o «Connections.csv» do LinkedIn" unless start

      rows = CSV.parse(lines[start..].join, headers: true, skip_blanks: true)
      rows.first(MAX_ROWS).each_with_index.filter_map do |row, index|
        value = ->(key) { COLUMNS[key].lazy.map { |h| row[h] }.find(&:present?).to_s.strip }
        name = [ value.(:first_name), value.(:last_name) ].join(" ").squish
        next if name.blank?
        Connection.new(index: index, name: name, url: value.(:url).presence, email: value.(:email).presence,
                       company: value.(:company).presence, position: value.(:position).presence,
                       connected_on: value.(:connected_on).presence)
      end
    rescue CSV::MalformedCSVError => e
      raise ArgumentError, "não consegui ler o ficheiro (#{e.message.truncate(80)})"
    end

    # Creates a contact per connection; ones already saved (same LinkedIn URL or name) are skipped.
    def self.import(user, connections)
      summary = Summary.new(created: 0, skipped: 0, failed: 0)
      connections.each do |connection|
        if exists?(user, connection)
          summary.skipped += 1
          next
        end
        contact = user.contacts.new(
          name: connection.name.truncate(200), role: connection.position&.truncate(200),
          email: (connection.email if connection.email.to_s.match?(URI::MailTo::EMAIL_REGEXP)),
          linkedin_url: (connection.url if connection.url.to_s.match?(%r{\Ahttps?://\S+\z}i)),
          company: company_for(user, connection.company),
          notes: ("Conexão no LinkedIn desde #{connection.connected_on}." if connection.connected_on)
        )
        contact.save ? summary.created += 1 : summary.failed += 1
      end
      AuditLog.record("contact.linkedin_import", user: user, **summary.to_h)
      summary
    end

    def self.exists?(user, connection)
      contacts = user.contacts
      (connection.url && contacts.exists?(linkedin_url: connection.url)) ||
        contacts.where("LOWER(name) = ?", connection.name.downcase).exists?
    end

    def self.company_for(user, name)
      return nil if name.blank?
      user.companies.named(name).first || user.companies.create(name: name.truncate(200)).then { |c| c.persisted? ? c : nil }
    end

    private_class_method :exists?, :company_for
  end
end

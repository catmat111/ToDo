require "csv"
require "stringio"

module JobApplications
  # Brings in the applications made on LinkedIn (Easy Apply included) through the EU
  # Member Data Portability API — the same token used for contacts. The rows go through
  # LinkedinImport, as if they came from the "Job Applications.csv" export, so listings,
  # applications and recruiters are created the same way and re-running only adds new ones.
  #
  #   JobApplications::LinkedinApiSync.call(user)  # => LinkedinImport::Summary
  class LinkedinApiSync
    def self.call(user, client: LinkedinPortabilityClient.new(user.linkedin_token))
      rows = client.job_applications
      LinkedinImport.call(user: user, io: StringIO.new(to_csv(rows)))
    end

    # The API's field names aren't documented; accept the CSV headers (English and
    # Portuguese) however they are written ("Job Title", "jobTitle", "job_title"…).
    def self.to_csv(rows)
      columns = LinkedinImport::COLUMNS
      CSV.generate do |csv|
        csv << columns.values.map(&:first)
        rows.each do |row|
          keyed = row.to_h.transform_keys { |key| squash(key) }
          csv << columns.values.map { |names| names.lazy.map { |name| keyed[squash(name)] }.find(&:present?) }
        end
      end
    end

    def self.squash(name) = I18n.transliterate(name.to_s).downcase.gsub(/[^a-z0-9]/, "")

    private_class_method :squash
  end
end

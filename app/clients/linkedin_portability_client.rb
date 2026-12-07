require "net/http"
require "json"

# LinkedIn's Member Data Portability API (Digital Markets Act): members in the EU/EEA and
# Switzerland read their own LinkedIn data with a token they generate themselves
# (developer app with the "Member Data Portability API (Member)" product → OAuth Token
# Generator). Only the Member Snapshot API is used, read-only.
#
#   LinkedinPortabilityClient.new(token).connections       # 1st-degree connections
#   LinkedinPortabilityClient.new(token).job_applications  # jobs applied to on LinkedIn (Easy Apply too)
#   LinkedinPortabilityClient.new(token).messages          # inbox messages, sent and received
#   # => [ { "First Name" => "Ana", "Last Name" => "Silva", "Company" => "…", "Position" => "…", … }, … ]
class LinkedinPortabilityClient
  class Error < StandardError; end
  class AuthError < Error; end

  URL = "https://api.linkedin.com/rest/memberSnapshotData".freeze
  VERSION = "202312".freeze # the only version this endpoint accepts
  MAX_PAGES = 100
  Response = Data.define(:status, :body)

  # Tests set a fake transport here (no network).
  class << self
    attr_accessor :fake_transport
  end

  def initialize(token, transport: nil)
    @token = token.to_s.strip
    @transport = transport || self.class.fake_transport || method(:net_http)
  end

  def connections = snapshot("CONNECTIONS")
  def job_applications = snapshot("JOB_APPLICATIONS")
  def messages = snapshot("INBOX")

  # Every page of one snapshot domain. LinkedIn says to keep paging until it answers
  # "No data found" (its "total" isn't reliable), so a 404 after the first page ends the list.
  def snapshot(domain)
    rows = []
    MAX_PAGES.times do |page|
      response = get(domain: domain, start: page)
      break if response.status == 404 && page.positive?
      data = check(response)
      element = Array(data["elements"]).first || {}
      items = Array(element["snapshotData"])
      rows.concat(items)
      break if items.empty? || Array(data.dig("paging", "links")).none? { |link| link["rel"] == "next" }
    end
    rows
  end

  def inspect
    "#<LinkedinPortabilityClient>" # never the token
  end

  private
    def get(**params)
      uri = URI("#{URL}?#{URI.encode_www_form(q: "criteria", **params)}")
      request = Net::HTTP::Get.new(uri)
      request["Authorization"] = "Bearer #{@token}"
      request["Linkedin-Version"] = VERSION
      request["Accept"] = "application/json"
      @transport.call(request, uri)
    rescue SystemCallError, SocketError, Net::OpenTimeout, Net::ReadTimeout => e
      raise Error, "não foi possível contactar o LinkedIn (#{e.class.name})"
    end

    def check(response)
      case response.status
      when 200..299 then JSON.parse(response.body.to_s)
      when 401 then raise AuthError, "o token do LinkedIn expirou ou é inválido — gera um novo"
      when 403 then raise AuthError, "o token não tem acesso à Member Data Portability API (só para quem está na UE/EEE ou Suíça)"
      when 404 then raise Error, "o LinkedIn ainda não tem estes dados prontos — tenta daqui a umas horas"
      else raise Error, "o LinkedIn respondeu #{response.status}"
      end
    rescue JSON::ParserError
      raise Error, "resposta inválida do LinkedIn"
    end

    def net_http(request, uri)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 30) { |http| http.request(request) }
      Response.new(status: response.code.to_i, body: response.body)
    end
end

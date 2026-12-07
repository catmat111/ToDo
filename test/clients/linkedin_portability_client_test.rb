require "test_helper"

class LinkedinPortabilityClientTest < ActiveSupport::TestCase
  Response = LinkedinPortabilityClient::Response

  def page(items, more:)
    links = more ? [ { "rel" => "next", "href" => "/rest/memberSnapshotData?q=criteria&domain=CONNECTIONS&start=1" } ] : []
    Response.new(status: 200, body: { paging: { links: links }, elements: [ { snapshotDomain: "CONNECTIONS", snapshotData: items } ] }.to_json)
  end

  test "reads every page of connections, with the right headers" do
    requests = []
    responses = [ page([ { "First Name" => "Ana" } ], more: true), page([ { "First Name" => "Rui" } ], more: true),
                  Response.new(status: 404, body: '{"message":"No data found for this memberId"}') ]
    transport = ->(request, uri) { requests << [ request, uri ]; responses.shift }

    rows = LinkedinPortabilityClient.new("tok", transport: transport).connections
    assert_equal %w[Ana Rui], rows.map { |r| r["First Name"] }
    request, uri = requests.first
    assert_equal "Bearer tok", request["Authorization"]
    assert_equal "202312", request["Linkedin-Version"]
    assert_match "domain=CONNECTIONS", uri.to_s
    assert_match "start=1", requests[1].last.to_s
  end

  test "an expired token is an AuthError" do
    transport = ->(*) { Response.new(status: 401, body: "{}") }
    assert_raises(LinkedinPortabilityClient::AuthError) { LinkedinPortabilityClient.new("old", transport: transport).connections }
  end

  test "never shows the token" do
    assert_no_match "segredo", LinkedinPortabilityClient.new("segredo").inspect
  end
end

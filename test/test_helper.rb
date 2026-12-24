# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "mailermine"
require "minitest/autorun"
require "socket"

# A minimal HTTP/1.1 server on a random local port. Records every request and
# answers from a handler: ->(req) { [status, headers, body] }.
class FakeAPI
  Request = Struct.new(:method, :path, :query, :headers, :body) do
    def json
      JSON.parse(body)
    end

    def query_values(name)
      URI.decode_www_form(query.to_s).select { |k, _| k == name }.map(&:last)
    end

    def param(name)
      query_values(name).first
    end
  end

  attr_reader :requests

  def initialize(&handler)
    @handler = handler || ->(_req) { [200, {}, { success: true, message: "OK", data: {} }] }
    @requests = []
    @lock = Mutex.new
    @server = TCPServer.new("127.0.0.1", 0)
    @thread = Thread.new { serve }
  end

  def url
    "http://127.0.0.1:#{@server.addr[1]}/api/v1"
  end

  def last
    @lock.synchronize { @requests.last }
  end

  def count
    @lock.synchronize { @requests.size }
  end

  def stop
    @thread.kill
    @server.close
  rescue IOError
    nil
  end

  private

  def serve
    loop do
      socket = @server.accept
      Thread.new(socket) { |s| handle(s) }
    end
  rescue IOError
    nil
  end

  def handle(socket)
    request_line = socket.gets.to_s
    method, target, = request_line.split(" ")
    headers = {}
    while (line = socket.gets) && line != "\r\n"
      name, value = line.split(":", 2)
      headers[name.strip.downcase] = value.to_s.strip
    end
    body = socket.read(headers["content-length"].to_i).to_s
    path, query = target.to_s.split("?", 2)
    request = Request.new(method, path, query, headers, body)
    @lock.synchronize { @requests << request }

    status, response_headers, response_body = @handler.call(request)
    response_body = JSON.generate(response_body) unless response_body.is_a?(String)
    response_headers = { "Content-Type" => "application/json" }.merge(response_headers || {})
    socket.write("HTTP/1.1 #{status} X\r\n")
    response_headers.merge("Content-Length" => response_body.bytesize.to_s, "Connection" => "close")
                    .each { |k, v| socket.write("#{k}: #{v}\r\n") }
    socket.write("\r\n#{response_body}")
  ensure
    socket.close
  end
end

module TestHelpers
  def fake_api(&handler)
    api = FakeAPI.new(&handler)
    (@fake_apis ||= []) << api
    api
  end

  def client_for(api, **options)
    MailerMine::Client.new(api_key: "mailermine_test_key", base_url: api.url,
                           max_retries: 0, max_retry_delay: 0, **options)
  end

  def ok(data)
    { success: true, message: "OK", data: data }
  end

  def page(items, current = 1, last = 1)
    { success: true, message: "OK", data: items,
      meta: { current_page: current, per_page: 15, total: items.size, last_page: last } }
  end

  def json(status, body, headers = {})
    ->(_req) { [status, headers, body] }
  end

  def teardown
    Array(defined?(@fake_apis) ? @fake_apis : nil).each(&:stop)
    super
  end
end

Minitest::Test.include(TestHelpers)

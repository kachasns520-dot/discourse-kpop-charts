# frozen_string_literal: true

module DiscourseKpopCharts
  module HttpClient
    MAX_RESPONSE_BYTES = 5.megabytes

    module_function

    def build(uri, open_timeout: 10, read_timeout: 20, total_timeout: 30)
      http = FinalDestination::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = open_timeout
      http.read_timeout = read_timeout
      http.total_timeout = total_timeout if http.respond_to?(:total_timeout=)
      http
    end

    def body(response, max_bytes: MAX_RESPONSE_BYTES)
      value = response.body.to_s
      raise "HTTP response too large (#{value.bytesize} bytes)" if value.bytesize > max_bytes

      value.force_encoding(Encoding::UTF_8)
    end
  end
end

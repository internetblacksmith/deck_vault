# frozen_string_literal: true

# What a request to another service raises when the service or the network
# fails, or answers with something that cannot be read
module NetworkErrors
  ALL = [
    HTTParty::Error, JSON::ParserError, SocketError, Timeout::Error, SystemCallError,
    OpenSSL::SSL::SSLError, IOError, Net::ProtocolError, Net::HTTPBadResponse,
    Net::HTTPHeaderSyntaxError, Zlib::Error, URI::InvalidURIError
  ].freeze
end

# frozen_string_literal: true

require_relative 'postgresql/version'
require_relative 'postgresql/errors'
require_relative 'postgresql/server_errors'
require_relative 'postgresql/protocol'
require_relative 'postgresql/encodings'
require_relative 'postgresql/notice'
require_relative 'postgresql/notification'
require_relative 'postgresql/result'
require_relative 'postgresql/types'
require_relative 'postgresql/type_registry'
require_relative 'postgresql/row_decoder'
require_relative 'postgresql/query_response'
require_relative 'postgresql/connection_environment'
require_relative 'postgresql/url_hosts'
require_relative 'postgresql/connection_url'
require_relative 'postgresql/password_file'
require_relative 'postgresql/server_list'
require_relative 'postgresql/protocol_versions'
require_relative 'postgresql/service_file'
require_relative 'postgresql/connection_service'
require_relative 'postgresql/ssl_options'
require_relative 'postgresql/target_session_attrs'
require_relative 'postgresql/connection_settings'
require_relative 'postgresql/deadline'
require_relative 'postgresql/channel'
require_relative 'postgresql/openssl_crypto'
require_relative 'postgresql/sasl_prep'
require_relative 'postgresql/scram'
require_relative 'postgresql/channel_binding'
require_relative 'postgresql/authenticator'
require_relative 'postgresql/socket_opener'
require_relative 'postgresql/tls_context'
require_relative 'postgresql/tls_negotiator'
require_relative 'postgresql/tls_server_end_point'
require_relative 'postgresql/connector'
require_relative 'postgresql/copy_writer'
require_relative 'postgresql/copy'
require_relative 'postgresql/outgoing_text'
require_relative 'postgresql/quoting'
require_relative 'postgresql/pipeline'
require_relative 'postgresql/portal'
require_relative 'postgresql/prepared_statement'
require_relative 'postgresql/statement_description'
require_relative 'postgresql/session'
require_relative 'postgresql/server_selector'
require_relative 'postgresql/connection'

# A PostgreSQL client, written in Ruby.
module PostgreSQL
  @crypto = OpenSSLCrypto.new

  class << self
    # Where password authentication gets SHA-256, HMAC, PBKDF2 and MD5 from: an
    # OpenSSLCrypto by default, or anything with the same methods.
    attr_accessor :crypto
  end

  # Opens a Connection. Takes a postgresql:// URL, keyword options (see
  # ConnectionSettings), or both.
  #
  # With a block, yields the connection, closes it when the block is done,
  # and returns the block's value.
  def self.connect(url = nil, **)
    connection = Connection.new(url, **)
    return connection unless block_given?

    begin
      yield connection
    ensure
      connection.close
    end
  end
end

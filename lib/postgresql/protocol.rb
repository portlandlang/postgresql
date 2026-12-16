# frozen_string_literal: true

module PostgreSQL
  # PostgreSQL's frontend/backend protocol, version 3: the messages a client
  # sends (Frontend) and receives (Backend), named as in PostgreSQL's "Message
  # Formats" documentation.
  module Protocol
    # Protocol version numbers, as sent in StartupMessage: major in the high
    # 16 bits, minor in the low 16.
    VERSION_3_0 = (3 << 16) | 0

    # PostgreSQL 18's, with longer cancel keys. 3.1 was never used.
    VERSION_3_2 = (3 << 16) | 2

    # Sent where the protocol version goes, to ask for TLS instead.
    SSL_REQUEST_CODE = (1234 << 16) | 5679

    # Sent where the protocol version goes, to cancel a query instead.
    CANCEL_REQUEST_CODE = (1234 << 16) | 5678

    # Format codes, for parameter values and result columns.
    FORMAT_CODES = { text: 0, binary: 1 }.freeze

    # What Describe and Close act on, by its type byte.
    TARGETS = { portal: 'P', statement: 'S' }.freeze
  end
end

require_relative 'protocol/backend/authentication'
require_relative 'protocol/backend/authentication_cleartext_password'
require_relative 'protocol/backend/authentication_md5_password'
require_relative 'protocol/backend/authentication_ok'
require_relative 'protocol/backend/authentication_sasl'
require_relative 'protocol/backend/authentication_sasl_continue'
require_relative 'protocol/backend/authentication_sasl_final'
require_relative 'protocol/backend/backend_key_data'
require_relative 'protocol/backend/bind_complete'
require_relative 'protocol/backend/close_complete'
require_relative 'protocol/backend/command_complete'
require_relative 'protocol/backend/copy_data'
require_relative 'protocol/backend/copy_done'
require_relative 'protocol/backend/copy_in_response'
require_relative 'protocol/backend/copy_out_response'
require_relative 'protocol/backend/data_row'
require_relative 'protocol/backend/empty_query_response'
require_relative 'protocol/backend/error_response'
require_relative 'protocol/backend/field_description'
require_relative 'protocol/backend/negotiate_protocol_version'
require_relative 'protocol/backend/no_data'
require_relative 'protocol/backend/notice_response'
require_relative 'protocol/backend/notification_response'
require_relative 'protocol/backend/parameter_description'
require_relative 'protocol/backend/parameter_status'
require_relative 'protocol/backend/parse_complete'
require_relative 'protocol/backend/portal_suspended'
require_relative 'protocol/backend/ready_for_query'
require_relative 'protocol/backend/row_description'
require_relative 'protocol/decoder'
require_relative 'protocol/authentication_request'
require_relative 'protocol/error_fields'
require_relative 'protocol/payload'
require_relative 'protocol/reader'
require_relative 'protocol/writer'
require_relative 'protocol/frontend/bind'
require_relative 'protocol/frontend/cancel_request'
require_relative 'protocol/frontend/close'
require_relative 'protocol/frontend/copy_data'
require_relative 'protocol/frontend/copy_done'
require_relative 'protocol/frontend/copy_fail'
require_relative 'protocol/frontend/describe'
require_relative 'protocol/frontend/execute'
require_relative 'protocol/frontend/flush'
require_relative 'protocol/frontend/parse'
require_relative 'protocol/frontend/password_message'
require_relative 'protocol/frontend/query'
require_relative 'protocol/frontend/sasl_initial_response'
require_relative 'protocol/frontend/sasl_response'
require_relative 'protocol/frontend/ssl_request'
require_relative 'protocol/frontend/startup_message'
require_relative 'protocol/frontend/sync'
require_relative 'protocol/frontend/terminate'

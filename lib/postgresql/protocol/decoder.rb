# frozen_string_literal: true

module PostgreSQL
  module Protocol
    # Turns a backend message's type byte and payload into a message object.
    class Decoder
      FORMATS = {
        0 => :text,
        1 => :binary
      }.freeze

      TRANSACTION_STATUSES = {
        'E' => :failed,
        'I' => :idle,
        'T' => :in_transaction
      }.freeze

      # The encoding of the text in messages (names, command tags, error
      # fields, parameter values), which follows the connection's
      # client_encoding. DataRow values stay binary, because only the
      # RowDescription says which of them are text.
      attr_accessor :encoding

      def initialize(encoding: Encoding::UTF_8)
        @encoding = encoding
      end

      # One branch per message type, written out rather than looked up and
      # dispatched with send, so it grows with the protocol.
      def decode(type:, payload:) # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength
        case type
        when '1' then Backend::ParseComplete.new
        when '2' then Backend::BindComplete.new
        when '3' then Backend::CloseComplete.new
        when 'A' then notification_response(payload)
        when 'C' then Backend::CommandComplete.new(tag: text(payload.cstring))
        when 'D' then data_row(payload)
        when 'E' then Backend::ErrorResponse.new(fields: error_fields(payload))
        when 'I' then Backend::EmptyQueryResponse.new
        when 'K' then backend_key_data(payload)
        when 'N' then Backend::NoticeResponse.new(fields: error_fields(payload))
        when 'R' then authentication(payload)
        when 'S' then parameter_status(payload)
        when 'T' then row_description(payload)
        when 'Z' then ready_for_query(payload)
        when 'n' then Backend::NoData.new
        when 's' then Backend::PortalSuspended.new
        when 't' then Backend::ParameterDescription.new(type_oids: Array.new(payload.int16) { payload.uint32 })
        else raise ProtocolError, "unknown message type #{type.inspect}"
        end
      end

      private

      # A length of -1 means NULL.
      def data_row(payload)
        values = Array.new(payload.int16) do
          length = payload.int32
          payload.bytes(length) unless length == -1
        end
        Backend::DataRow.new(values:)
      end

      def error_fields(payload) = ErrorFields.new(encoding:).decode(payload)

      def field_description(payload)
        Backend::FieldDescription.new(
          name: text(payload.cstring),
          table_oid: payload.uint32,
          column_number: payload.int16,
          type_oid: payload.uint32,
          type_size: payload.int16,
          type_modifier: payload.int32,
          format: format(payload.int16)
        )
      end

      def format(code)
        FORMATS.fetch(code) { raise ProtocolError, "unknown format code #{code}" }
      end

      def row_description(payload)
        fields = Array.new(payload.int16) { field_description(payload) }
        Backend::RowDescription.new(fields:)
      end

      def authentication(payload)
        request = payload.int32
        case request
        when 0  then Backend::AuthenticationOk.new
        when 3  then Backend::AuthenticationCleartextPassword.new
        when 5  then Backend::AuthenticationMD5Password.new(salt: payload.bytes(4))
        when 10 then Backend::AuthenticationSASL.new(mechanisms: sasl_mechanisms(payload))
        when 11 then Backend::AuthenticationSASLContinue.new(data: payload.rest)
        when 12 then Backend::AuthenticationSASLFinal.new(data: payload.rest)
        else raise ProtocolError, "unsupported authentication request: #{request}"
        end
      end

      # Names, each null-terminated, then an empty one.
      def sasl_mechanisms(payload)
        mechanisms = []
        while (mechanism = text(payload.cstring)) != ''
          mechanisms << mechanism
        end
        mechanisms
      end

      # The secret key is 4 bytes in protocol 3.0, and up to 256 in 3.2.
      def backend_key_data(payload)
        Backend::BackendKeyData.new(process_id: payload.int32, secret_key: payload.rest)
      end

      def notification_response(payload)
        Backend::NotificationResponse.new(process_id: payload.int32,
                                          channel: text(payload.cstring),
                                          payload: text(payload.cstring))
      end

      def parameter_status(payload)
        Backend::ParameterStatus.new(name: text(payload.cstring), value: text(payload.cstring))
      end

      def text(bytes) = bytes.force_encoding(encoding)

      def ready_for_query(payload)
        status = payload.byte
        transaction_status = TRANSACTION_STATUSES.fetch(status) do
          raise ProtocolError, "unknown transaction status #{status.inspect}"
        end
        Backend::ReadyForQuery.new(transaction_status:)
      end
    end
  end
end

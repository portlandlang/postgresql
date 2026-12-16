# frozen_string_literal: true

module PostgreSQL
  module Protocol
    # Turns a backend message's type byte and payload into a message object.
    class Decoder
      TRANSACTION_STATUSES = {
        'E' => :failed,
        'I' => :idle,
        'T' => :in_transaction
      }.freeze

      def decode(type:, payload:)
        case type
        when 'K' then backend_key_data(payload)
        when 'R' then authentication(payload)
        when 'S' then parameter_status(payload)
        when 'Z' then ready_for_query(payload)
        else raise ProtocolError, "unknown message type #{type.inspect}"
        end
      end

      private

      def authentication(payload)
        request = payload.int32
        return Backend::AuthenticationOk.new if request.zero?

        raise ProtocolError, "unsupported authentication request: #{request}"
      end

      # The secret key is 4 bytes in protocol 3.0, and up to 256 in 3.2.
      def backend_key_data(payload)
        Backend::BackendKeyData.new(process_id: payload.int32, secret_key: payload.rest)
      end

      def parameter_status(payload)
        Backend::ParameterStatus.new(name: payload.cstring, value: payload.cstring)
      end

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

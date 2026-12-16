# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The server is ready for the next query. transaction_status is :idle
      # (no transaction), :in_transaction, or :failed (a transaction that
      # failed and must be rolled back).
      ReadyForQuery = Data.define(:transaction_status)
    end
  end
end

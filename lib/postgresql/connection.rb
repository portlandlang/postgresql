# frozen_string_literal: true

module PostgreSQL
  # A connection to a PostgreSQL server. It connects and finishes startup
  # when created. Close it when done.
  class Connection
    # The ConnectionSettings it was made with.
    attr_reader :settings

    # The host of the server it's connected to: one of the settings' hosts.
    def host = @server_settings.host

    # The port of the server it's connected to.
    def port = @server_settings.port

    # Takes a postgresql:// URL, keyword options (see ConnectionSettings), or
    # both.
    #
    # Values are Strings in the server's text format, as in pg, unless
    # decode_types is true. Then they're decoded by type, with Types:
    # bool as true or false; int2, int4, int8 and oid as Integer; float4 and
    # float8 as Float; numeric as BigDecimal; bytea as a binary String; date
    # as Date; timestamp (as local time) and timestamptz as Time; json and
    # jsonb with JSON.parse; and arrays as Arrays. A domain decodes as its
    # base type. Other types, like text and enums, stay Strings. See
    # TypeRegistry.
    #
    # Binary results (see #query's result_format) decode to the same values,
    # with text types and enums in the client encoding and uuid as its usual
    # text. Other types stay binary Strings. Infinite dates and timestamps
    # stay Strings, as in text; finite ones decode however old or far off,
    # and timestamptz is in local time, as in pg.
    def initialize(url = nil, decode_types: false, **)
      @settings = ConnectionSettings.new(url:, **)
      @decode_types = decode_types
      connect
    end

    # Whether values are decoded by type. See #initialize.
    def decode_types? = @decode_types

    # Asks the server to cancel the query this connection is running, if
    # any, from another thread or fiber. It goes on a new connection, so
    # this one stays free for the query, which raises QueryCanceled if the
    # server cancels it in time. With no query running, nothing happens.
    def cancel
      raise ConnectionError, 'the server sent no key to cancel queries with' unless @backend_key_data

      Connector.new(@server_settings).cancel(@backend_key_data, tls: ssl?)
    end

    def close = @channel.close

    def closed? = @channel.closed?

    # Runs sql, a COPY … FROM STDIN, and yields a CopyWriter to write its
    # data to, in COPY's format, with <<. Returns the Result, whose
    # affected_rows is the number of rows copied. If the block raises, or
    # leaves early, the COPY is rolled back, and what it raised is raised.
    def copy_in(sql, &)
      raise ArgumentError, 'copy_in needs a block to write the data' unless block_given?

      @session.copy_in(sql, &)
    end

    # Runs sql, a COPY … TO STDOUT, and yields each row of its data, in
    # COPY's format: text in the client encoding, or binary. Returns the
    # Result, whose affected_rows is the number of rows copied. Without a
    # block, returns an Enumerator. Leaving the block early is fine.
    def copy_out(sql, &)
      return enum_for(:copy_out, sql) unless block_given?

      @session.copy_out(sql, &)
    end

    # Runs sql, like #query, but yields each row as a Hash by column name as
    # it's fetched, batch_size rows at a time, so all of them needn't fit in
    # memory. Without a block, returns an Enumerator. Leaving the block
    # early is fine.
    #
    # With decode_types, sql is prepared first, so the types of its columns
    # can be looked up before its rows come: they can't be while they're
    # coming. That's two more round trips.
    #
    # result_format is as for #query.
    def each_row(sql, *params, batch_size: 1000, result_format: :text, &)
      return enum_for(:each_row, sql, *params, batch_size:, result_format:) unless block_given?
      return each_prepared_row(sql, params, batch_size:, result_format:, &) if decode_types?

      @session.each_row(params, batch_size:, result_format:, sql:, &)
    end

    # text with single quotes doubled, to put between single quotes in SQL.
    # Backslashes are doubled too if the server's
    # standard_conforming_strings is off. See Quoting.
    def escape_string(text) = quoting.escape_string(text)

    # The Ruby Encoding for the server's client_encoding: what text comes
    # back in, and what queries are converted to.
    def encoding = @channel.encoding

    # Calls the block with each Notice the server sends from now on, in place
    # of the default, which prints it to stderr like libpq does.
    def on_notice(&) = @channel.on_notice(&)

    # The server's reported settings, by name: server_version,
    # server_encoding, client_encoding, TimeZone, and others.
    def parameters = @channel.parameters

    # Yields a Pipeline to add queries to, with Pipeline#query, then sends
    # them all at once, ending with one Sync, and returns a Result for each.
    # That saves a round trip per query.
    #
    # Outside a transaction block, they run as one transaction. An error
    # skips the queries after it and rolls back the ones before; the first
    # error is raised, and the connection is still usable.
    #
    # Everything is sent before any results are read, so keep pipelines to
    # what the socket's buffers can hold both ways.
    def pipeline(&) = @session.pipeline(&)

    # Prepares sql, one statement with $1, $2, … for its parameters, on the
    # server, and returns a PreparedStatement to run it with. Raises
    # ServerError if the server can't prepare it.
    def prepare(sql) = @session.prepare(sql)

    # The server process serving this connection.
    def process_id = @backend_key_data&.process_id

    # name as a quoted SQL identifier, for a table or column name that
    # parameters can't stand in for. An Array is a qualified name. See
    # Quoting.
    def quote_identifier(name) = quoting.quote_identifier(name)

    # text as a quoted SQL literal. Bound parameters are better, where they
    # can go. See Quoting.
    def quote_literal(text) = quoting.quote_literal(text)

    # The protocol version in use, "3.0" or "3.2". See
    # ConnectionSettings's max_protocol_version.
    attr_reader :protocol_version

    # Runs sql and returns a Result. Raises ServerError if the server reports
    # an error, after which the connection is still usable.
    #
    # Without params, it's a simple query: sql can hold several statements,
    # and the Result is the last one's.
    #
    # With params, sql is one statement, with $1, $2, … for them. They're
    # sent apart from it, as text, never put into it: nil is NULL, a String
    # goes as it is, and anything else as its to_s.
    #
    # Values come in the server's text format, unless result_format is
    # :binary, as with pg's result_format 1. Then they come in its binary
    # format, as binary Strings, or decoded with decode_types. sql is one
    # statement then, even without params.
    def query(sql, *params, result_format: :text) = @session.query(sql, params, result_format:)

    # Whether the connection is encrypted with TLS.
    def ssl? = @channel.ssl?

    # :idle, :in_transaction or :failed, as of the last ReadyForQuery.
    def transaction_status = @session.transaction_status

    # The oldest Notification from a channel this connection LISTENs to that
    # hasn't been returned yet, whether it came with a query or arrives
    # while waiting. Waits up to timeout seconds; nil waits indefinitely,
    # and 0 doesn't wait. Returns nil if none arrives in time.
    def wait_for_notification(timeout: nil)
      raise ConnectionError, 'connection is closed' if closed?

      @channel.wait_for_notification(timeout)
    end

    private

    def each_prepared_row(sql, params, batch_size:, result_format:, &)
      statement = prepare(sql)
      statement.each_row(*params, batch_size:, result_format:, &)
    ensure
      statement.close if statement && !closed?
    end

    # Quoting for the client encoding and standard_conforming_strings as
    # they are now.
    def quoting
      standard_conforming_strings = parameters['standard_conforming_strings'] != 'off'
      Quoting.new(encoding:, standard_conforming_strings:)
    end

    # Connects as the settings say. See ServerSelector and Connector.
    def connect
      connector = ServerSelector.new(settings).connect
      @server_settings = connector.settings
      @channel = connector.channel
      @backend_key_data = connector.backend_key_data
      @protocol_version = connector.protocol_version
      @session = Session.new(@channel, transaction_status: connector.transaction_status, decode_types: @decode_types)
    end
  end
end

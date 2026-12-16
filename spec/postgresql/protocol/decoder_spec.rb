# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Decoder do
  # Every message the server sent after the startup's ReadyForQuery.
  def query_response(session)
    File.open(session_path(session, :backend), 'rb') do |io|
      reader = PostgreSQL::Protocol::Reader.new(io, decoder: described_class.new)
      messages = []
      while (message = reader.read_message)
        messages << message
      end
      messages.drop_while { !it.is_a?(PostgreSQL::Protocol::Backend::ReadyForQuery) }.drop(1)
    end
  end

  def field(name, type_oid:, type_size:)
    PostgreSQL::Protocol::Backend::FieldDescription.new(
      name:,
      table_oid: 0,
      column_number: 0,
      type_oid:,
      type_size:,
      type_modifier: -1,
      format: :text
    )
  end

  def row_description(*fields) = PostgreSQL::Protocol::Backend::RowDescription.new(fields:)
  def data_row(*values)        = PostgreSQL::Protocol::Backend::DataRow.new(values:)
  def command_complete(tag)    = PostgreSQL::Protocol::Backend::CommandComplete.new(tag:)
  def ready                    = PostgreSQL::Protocol::Backend::ReadyForQuery.new(transaction_status: :idle)

  it 'decodes a query that returns one row' do
    expect(query_response('simple_query')).to eq(
      [
        row_description(field('one', type_oid: 23, type_size: 4)),
        data_row('1'),
        command_complete('SELECT 1'),
        ready
      ]
    )
  end

  it 'decodes several rows, with NULL as nil' do
    expect(query_response('rows')).to eq(
      [
        row_description(field('number', type_oid: 23, type_size: 4), field('name', type_oid: 25, type_size: -1)),
        data_row('1', 'one'),
        data_row('2', nil),
        command_complete('SELECT 2'),
        ready
      ]
    )
  end

  describe 'the extended query protocol' do
    def parse_complete = PostgreSQL::Protocol::Backend::ParseComplete.new
    def bind_complete  = PostgreSQL::Protocol::Backend::BindComplete.new
    def close_complete = PostgreSQL::Protocol::Backend::CloseComplete.new

    it 'decodes a query with parameters' do
      expect(query_response('bind')).to eq(
        [
          parse_complete,
          bind_complete,
          row_description(field('next', type_oid: 23, type_size: 4)),
          data_row('42'),
          command_complete('SELECT 1'),
          ready
        ]
      )
    end

    it 'decodes NoData, for a command that returns no rows' do
      expect(query_response('bind_command')).to eq(
        [parse_complete, bind_complete, PostgreSQL::Protocol::Backend::NoData.new, command_complete('CREATE TABLE'),
         ready]
      )
    end

    it "decodes a prepared statement's description: its parameter types, then its columns" do
      expect(query_response('describe').first(5)).to eq(
        [
          parse_complete,
          ready,
          PostgreSQL::Protocol::Backend::ParameterDescription.new(type_oids: [23]),
          row_description(field('number', type_oid: 23, type_size: 4)),
          ready
        ]
      )
    end

    it 'decodes closing a prepared statement' do
      expect(query_response('prepared').last(2)).to eq([close_complete, ready])
    end
  end

  it 'decodes a command that returns no rows' do
    expect(query_response('command')).to eq([command_complete('CREATE TABLE'), ready])
  end

  it 'decodes each statement of a multi-statement query' do
    expect(query_response('multiple_statements')).to eq(
      [
        row_description(field('?column?', type_oid: 23, type_size: 4)),
        data_row('1'),
        command_complete('SELECT 1'),
        row_description(field('?column?', type_oid: 23, type_size: 4)),
        data_row('2'),
        command_complete('SELECT 1'),
        ready
      ]
    )
  end

  it 'decodes an error, with its fields by name' do
    expect(query_response('error')).to match(
      [
        an_instance_of(PostgreSQL::Protocol::Backend::ErrorResponse)
          .and(have_attributes(fields: include(severity: 'ERROR', code: '22012', message: 'division by zero'))),
        ready
      ]
    )
  end

  it 'decodes a notice, followed by the rest of the response' do
    expect(query_response('notice')).to match(
      [
        an_instance_of(PostgreSQL::Protocol::Backend::NoticeResponse)
          .and(have_attributes(fields: include(severity: 'NOTICE', code: '00000', message: 'hello'))),
        command_complete('DO'),
        ready
      ]
    )
  end

  it 'decodes a notification' do
    expect(query_response('notification')).to include(
      an_instance_of(PostgreSQL::Protocol::Backend::NotificationResponse)
        .and(have_attributes(process_id: an_instance_of(Integer), channel: 'things', payload: 'hello'))
    )
  end

  it 'decodes a notification after the commands that caused it' do
    expect(query_response('notification')).to match(
      [command_complete('LISTEN'), command_complete('NOTIFY'),
       an_instance_of(PostgreSQL::Protocol::Backend::NotificationResponse), ready]
    )
  end

  describe 'COPY' do
    def copy_data(data) = PostgreSQL::Protocol::Backend::CopyData.new(data:)
    def copy_done = PostgreSQL::Protocol::Backend::CopyDone.new

    it 'decodes a COPY TO STDOUT: its rows, one per CopyData' do
      expect(query_response('copy_out')).to eq(
        [
          PostgreSQL::Protocol::Backend::CopyOutResponse.new(format: :text, column_formats: %i[text text]),
          copy_data("1\tone\n"),
          copy_data("2\t\\N\n"),
          copy_done,
          command_complete('COPY 2'),
          ready
        ]
      )
    end

    it 'decodes a binary COPY TO STDOUT' do
      expect(query_response('copy_out_binary').first)
        .to eq(PostgreSQL::Protocol::Backend::CopyOutResponse.new(format: :binary, column_formats: %i[binary binary]))
    end

    it 'keeps CopyData binary' do
      data = query_response('copy_out_binary')[1].data

      expect([data.encoding, data.byteslice(0, 6)]).to eq([Encoding::BINARY, 'PGCOPY'.b])
    end

    it 'decodes a COPY FROM STDIN' do
      expect(query_response('copy_in').drop(2)).to eq(
        [
          PostgreSQL::Protocol::Backend::CopyInResponse.new(format: :text, column_formats: %i[text text]),
          command_complete('COPY 2'),
          ready
        ]
      )
    end
  end

  it 'decodes an empty query' do
    expect(query_response('empty_query')).to eq([PostgreSQL::Protocol::Backend::EmptyQueryResponse.new, ready])
  end

  it 'decodes a SCRAM-SHA-256 exchange' do
    File.open(session_path('scram_sha_256', :backend), 'rb') do |io|
      reader = PostgreSQL::Protocol::Reader.new(io, decoder: described_class.new)
      messages = Array.new(4) { reader.read_message }

      expect(messages).to match(
        [
          PostgreSQL::Protocol::Backend::AuthenticationSASL.new(mechanisms: ['SCRAM-SHA-256']),
          an_object_having_attributes(class: PostgreSQL::Protocol::Backend::AuthenticationSASLContinue,
                                      data: start_with('r=')),
          an_object_having_attributes(class: PostgreSQL::Protocol::Backend::AuthenticationSASLFinal,
                                      data: start_with('v=')),
          PostgreSQL::Protocol::Backend::AuthenticationOk.new
        ]
      )
    end
  end

  it 'decodes a request for an MD5 password, with its salt, then the server accepting it' do
    File.open(session_path('md5_password', :backend), 'rb') do |io|
      reader = PostgreSQL::Protocol::Reader.new(io, decoder: described_class.new)

      expect([reader.read_message, reader.read_message]).to match(
        [
          an_object_having_attributes(class: PostgreSQL::Protocol::Backend::AuthenticationMD5Password,
                                      salt: "\x95JCv".b),
          PostgreSQL::Protocol::Backend::AuthenticationOk.new
        ]
      )
    end
  end

  it 'decodes a request for a cleartext password, then the server accepting it' do
    File.open(session_path('cleartext_password', :backend), 'rb') do |io|
      reader = PostgreSQL::Protocol::Reader.new(io, decoder: described_class.new)

      expect([reader.read_message, reader.read_message]).to eq(
        [
          PostgreSQL::Protocol::Backend::AuthenticationCleartextPassword.new,
          PostgreSQL::Protocol::Backend::AuthenticationOk.new
        ]
      )
    end
  end
end

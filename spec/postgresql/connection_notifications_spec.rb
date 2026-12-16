# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  describe '#wait_for_notification' do
    subject(:connection) { described_class.new(**server_options) }

    let(:notifier) { described_class.new(**server_options) }

    before { connection.query('listen things') }

    after do
      connection.close
      notifier.close
    end

    # Notifies "later" on things from another thread, a moment from now.
    def notify_later
      Thread.new do
        sleep 0.2
        notifier.query("notify things, 'later'")
      end
    end

    it 'returns a notification that came with a query' do
      connection.query("notify things, 'hello'")

      expect(connection.wait_for_notification(timeout: 0))
        .to eq(PostgreSQL::Notification.new(channel: 'things', payload: 'hello', process_id: connection.process_id))
    end

    it 'returns one from another connection' do
      notifier.query("notify things, 'hello'")

      expect(connection.wait_for_notification(timeout: 5))
        .to have_attributes(channel: 'things', payload: 'hello', process_id: notifier.process_id)
    end

    it 'waits for one to arrive' do
      notify_later

      expect(connection.wait_for_notification(timeout: 5)).to have_attributes(payload: 'later')
    end

    it 'returns nil when none arrives in time' do
      expect(connection.wait_for_notification(timeout: 0.05)).to be_nil
    end

    it 'returns them in the order they came' do
      notifier.query("notify things, 'one'; notify things, 'two'")
      payloads = Array.new(2) { connection.wait_for_notification(timeout: 5).payload }

      expect(payloads).to eq(%w[one two])
    end

    it 'has an empty payload when NOTIFY gives none' do
      notifier.query('notify things')

      expect(connection.wait_for_notification(timeout: 5).payload).to eq('')
    end

    it 'leaves the connection usable' do
      notifier.query("notify things, 'hello'")
      connection.wait_for_notification(timeout: 5)

      expect(connection.query('select 1 as one').rows).to eq([['1']])
    end

    context 'with TLS' do
      subject(:connection) { described_class.new(**server_options(sslmode: 'verify-full')) }

      it 'waits for one to arrive' do
        notifier.query("notify things, 'secret'")

        expect(connection.wait_for_notification(timeout: 5)).to have_attributes(payload: 'secret')
      end
    end
  end
end

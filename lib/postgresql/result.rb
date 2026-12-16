# frozen_string_literal: true

module PostgreSQL
  # The result of one statement: its columns, its rows, and the command tag
  # the server finished it with. Values are Strings in the server's text
  # format, or nil for NULL.
  #
  # Enumerable over the rows, each as a Hash by column name.
  class Result
    include Enumerable

    # "SELECT 2", "INSERT 0 1", "CREATE TABLE", … or nil for an empty query.
    attr_reader :command_tag

    # Protocol::Backend::FieldDescription for each column.
    attr_reader :fields

    # Each row as an Array of values, in column order.
    attr_reader :rows

    def initialize(fields:, rows:, command_tag:)
      @fields = fields
      @rows = rows
      @command_tag = command_tag
      freeze
    end

    # The number at the end of the command tag: rows inserted, updated,
    # deleted, selected, … or nil when the tag has no count.
    def affected_rows
      return if command_tag.nil?

      Integer(command_tag.split.last, exception: false)
    end

    def columns = fields.map(&:name)

    def each
      return to_enum(:each) { size } unless block_given?

      names = columns
      rows.each { |values| yield names.zip(values).to_h }
      self
    end

    def size = rows.size
  end
end

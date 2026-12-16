# frozen_string_literal: true

module PostgreSQL
  module Protocol
    # Decodes the fields of an ErrorResponse or NoticeResponse into a Hash by
    # name: pairs of a code byte and a string, ended by a zero byte.
    class ErrorFields
      # Clients must ignore codes they don't know, so later servers can add
      # more.
      NAMES = {
        'C' => :code,
        'D' => :detail,
        'F' => :file,
        'H' => :hint,
        'L' => :line,
        'M' => :message,
        'P' => :position,
        'R' => :routine,
        'S' => :localized_severity,
        'V' => :severity,
        'W' => :where,
        'c' => :column_name,
        'd' => :data_type_name,
        'n' => :constraint_name,
        'p' => :internal_position,
        'q' => :internal_query,
        's' => :schema_name,
        't' => :table_name
      }.freeze

      def initialize(encoding:)
        @encoding = encoding
      end

      def decode(payload)
        fields = {}
        while (code = payload.byte) != "\0"
          value = payload.cstring.force_encoding(@encoding)
          name = NAMES[code]
          fields[name] = value if name
        end
        fields
      end
    end
  end
end

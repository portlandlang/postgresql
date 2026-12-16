# frozen_string_literal: true

module PostgreSQL
  # PostgreSQL's character set names, as the server reports them in
  # client_encoding, mapped to Ruby encodings.
  class Encodings
    # PostgreSQL name => Ruby encoding name. SQL_ASCII is binary because the
    # server doesn't check what's in it. JOHAB and SHIFT_JIS_2004 have no Ruby
    # encoding, so they're binary too.
    RUBY_NAMES = {
      'BIG5' => 'Big5',
      'EUC_CN' => 'GB2312',
      'EUC_JIS_2004' => 'EUC-JIS-2004',
      'EUC_JP' => 'EUC-JP',
      'EUC_KR' => 'EUC-KR',
      'EUC_TW' => 'EUC-TW',
      'GB18030' => 'GB18030',
      'GBK' => 'GBK',
      'ISO_8859_5' => 'ISO-8859-5',
      'ISO_8859_6' => 'ISO-8859-6',
      'ISO_8859_7' => 'ISO-8859-7',
      'ISO_8859_8' => 'ISO-8859-8',
      'JOHAB' => 'ASCII-8BIT',
      'KOI8R' => 'KOI8-R',
      'KOI8U' => 'KOI8-U',
      'LATIN1' => 'ISO-8859-1',
      'LATIN2' => 'ISO-8859-2',
      'LATIN3' => 'ISO-8859-3',
      'LATIN4' => 'ISO-8859-4',
      'LATIN5' => 'ISO-8859-9',
      'LATIN6' => 'ISO-8859-10',
      'LATIN7' => 'ISO-8859-13',
      'LATIN8' => 'ISO-8859-14',
      'LATIN9' => 'ISO-8859-15',
      'LATIN10' => 'ISO-8859-16',
      'MULE_INTERNAL' => 'Emacs-Mule',
      'SHIFT_JIS_2004' => 'ASCII-8BIT',
      'SJIS' => 'Windows-31J',
      'SQL_ASCII' => 'ASCII-8BIT',
      'UHC' => 'CP949',
      'UTF8' => 'UTF-8',
      'WIN866' => 'IBM866',
      'WIN874' => 'Windows-874',
      'WIN1250' => 'Windows-1250',
      'WIN1251' => 'Windows-1251',
      'WIN1252' => 'Windows-1252',
      'WIN1253' => 'Windows-1253',
      'WIN1254' => 'Windows-1254',
      'WIN1255' => 'Windows-1255',
      'WIN1256' => 'Windows-1256',
      'WIN1257' => 'Windows-1257',
      'WIN1258' => 'Windows-1258'
    }.freeze

    # The Ruby Encoding for a PostgreSQL character set name, or binary for a
    # name it doesn't know.
    def ruby_encoding(postgresql_name)
      Encoding.find(RUBY_NAMES.fetch(postgresql_name.to_s, 'ASCII-8BIT'))
    end
  end
end

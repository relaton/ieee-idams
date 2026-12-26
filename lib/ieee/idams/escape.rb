# frozen_string_literal: true

require "lutaml/model"

module Ieee
  module Idams
    # HTML entity decoding without the CGI library (relaton#904, #902).
    #
    # `CGI` and `cgi/escape` keep class variables (`@@accept_charset`) and a
    # non-shareable escape table, so a non-main Ractor raises
    # `Ractor::IsolationError` the moment it touches them — a crawler that
    # reads IDAMS records from a worker pool therefore cannot load `cgi` at all.
    #
    # The names come from the lutaml table, a frozen Hash of Integers, which is
    # shareable across Ractors.
    module Escape
      extend self

      CODEPOINTS_BY_NAME = Lutaml::Xml::HtmlEntities::NAMED_TO_CODEPOINT

      ENTITY = /&(?:#x([0-9a-fA-F]+)|#(\d+)|([A-Za-z][A-Za-z0-9]*));/

      MISCAPITALIZED_CURLY_QUOTE = /\A[LR][sd]quo\z/

      # Expands the numeric references and the HTML 4 entity names, plus
      # `&apos;`. A numeric reference is read as a Unicode codepoint, so
      # `&#8211;` is an en dash. Names are case-sensitive, but `&Ldquo;`,
      # `&Rdquo;`, `&Lsquo;` and `&Rsquo;` are read as the curly quotes. An
      # unknown name and a bare `&` stay as written.
      #
      # @param string [String, nil]
      # @return [String]
      def unescape_html(string)
        string.to_s.gsub(ENTITY) do |entity|
          hexadecimal, decimal, name = Regexp.last_match.captures
          codepoint = hexadecimal&.hex || decimal&.to_i || codepoint_for(name)
          codepoint ? [codepoint].pack("U") : entity
        end
      end

      private

      def codepoint_for(name)
        CODEPOINTS_BY_NAME.fetch(name) do
          if MISCAPITALIZED_CURLY_QUOTE.match?(name)
            CODEPOINTS_BY_NAME[name.downcase]
          end
        end
      end
    end
  end
end

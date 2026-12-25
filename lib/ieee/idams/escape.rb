# frozen_string_literal: true

module Ieee
  module Idams
    # HTML entity decoding without the CGI library (relaton#904, #902).
    #
    # `CGI` and `cgi/escape` keep class variables (`@@accept_charset`) and a
    # non-shareable escape table, so a non-main Ractor raises
    # `Ractor::IsolationError` the moment it touches them — a crawler that
    # reads IDAMS records from a worker pool therefore cannot load `cgi` at all.
    #
    # `Relaton::Core::Escape` is the same decoder on the relaton side; it lives
    # here too because this gem is a leaf model and must not depend on relaton.
    module Escape
      extend self

      # Every value is a frozen literal, so the frozen table is shareable
      # across Ractors.
      NAMED_ENTITIES = {
        "amp" => "&", "lt" => "<", "gt" => ">", "quot" => '"', "apos" => "'"
      }.freeze

      # `&amp;`, `&#39;`, `&#x27;`. An unknown name does not match, so
      # `&nbsp;` and a bare `&` stay as written.
      ENTITY = /&(?:#x([0-9a-fA-F]+)|#(\d+)|(amp|lt|gt|quot|apos));/

      # Expands the entities `CGI.unescapeHTML` expanded, plus `&apos;` which it
      # left alone. A numeric reference is read as a Unicode codepoint, so
      # `&#8211;` is an en dash.
      #
      # @param string [String, nil]
      # @return [String]
      def unescape_html(string)
        string.to_s.gsub(ENTITY) do
          if Regexp.last_match(1) then [Regexp.last_match(1).hex].pack("U")
          elsif Regexp.last_match(2) then [Regexp.last_match(2).to_i].pack("U")
          else NAMED_ENTITIES[Regexp.last_match(3)]
          end
        end
      end
    end
  end
end

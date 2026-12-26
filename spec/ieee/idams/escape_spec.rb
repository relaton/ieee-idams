# frozen_string_literal: true

require "open3"
require "rbconfig"

RSpec.describe Ieee::Idams::Escape do
  it "expands the five named entities" do
    expect(described_class.unescape_html("&amp;&lt;&gt;&quot;&apos;"))
      .to eq(%q(&<>"'))
  end

  it "expands the decimal and hex character references" do
    expect(described_class.unescape_html("&#39;&#x27;&#8211;&#x2013;"))
      .to eq("''––")
  end

  it "expands the HTML 4 names" do
    expect(described_class.unescape_html("&trade;&reg;&ldquo;&rdquo;&frac12;"))
      .to eq("\u2122\u00AE\u201C\u201D\u00BD")
  end

  it "expands every name in the lutaml table" do
    table = Lutaml::Xml::HtmlEntities::NAMED_TO_CODEPOINT
    names = table.keys.map { |name| "&#{name};" }.join

    expect(described_class.unescape_html(names))
      .to eq(table.values.pack("U*"))
  end

  it "accepts a capital first letter in a curly quote name" do
    expect(described_class.unescape_html("&Ldquo;A&Rdquo; &Lsquo;B&Rsquo;"))
      .to eq("\u201CA\u201D \u2018B\u2019")
  end

  it "keeps the case of a name significant" do
    names = "&Dagger;&dagger;&Prime;&prime;&Eacute;&eacute;"

    expect(described_class.unescape_html(names))
      .to eq("\u2021\u2020\u2033\u2032\u00C9\u00E9")
  end

  it "leaves an entity it does not know alone" do
    unknown = "&nope; &LDQUO; &Trade; &Lt; &trade"

    expect(described_class.unescape_html("#{unknown} &amp;"))
      .to eq("#{unknown} &")
  end

  it "decodes only once" do
    expect(described_class.unescape_html("&amp;trade; &amp;amp; &#38;reg;"))
      .to eq("&trade; &amp; &reg;")
  end

  it "does not raise for an invalid codepoint" do
    expect(described_class.unescape_html("&#x110000;&#0;&#xD800;"))
      .to eq([0x110000, 0, 0xD800].pack("U*"))
  end

  it "leaves a bare ampersand alone" do
    expect(described_class.unescape_html("A & B")).to eq("A & B")
  end

  it "answers an empty string for nil" do
    expect(described_class.unescape_html(nil)).to eq("")
  end

  it "keeps its constants shareable", if: defined?(Ractor) do
    constants = described_class.constants.map do |name|
      described_class.const_get(name)
    end

    expect(constants).to all(satisfy { |value| Ractor.shareable?(value) })
  end

  it "is loaded together with the gem" do
    script = 'require "ieee-idams"; print Ieee::Idams.autoload?(:Escape).inspect'
    stdout, = Open3.capture3(RbConfig.ruby, "-I", "lib", "-e", script)

    expect(stdout).to eq("nil")
  end

  # The reason this module exists (relaton#902, relaton#904): CGI's class
  # variables and its non-shareable escape table raise Ractor::IsolationError
  # in a non-main Ractor, so a crawler's worker pool could not read a title at
  # all. The decoder itself has to be callable where the crawler calls it.
  if defined?(Ractor)
    it "decodes a title in a non-main Ractor" do
      # A worker Ractor resolves constants on its own: `described_class` is a
      # method of the example group, which the block cannot reach.
      ractor = Ractor.new("A &amp; B&#8211;C&trade; &Ldquo;D&Rdquo;") do |raw|
        Ieee::Idams::Escape.unescape_html(raw) # rubocop:disable RSpec/DescribedClass
      end

      # Ractor#take is Ractor#value from Ruby 4.0 (the port refactor); the
      # suite runs on 3.4 beside it.
      title = Ractor.method_defined?(:value) ? ractor.value : ractor.take

      expect(title).to eq("A & B–C\u2122 \u201CD\u201D")
    end
  end
end

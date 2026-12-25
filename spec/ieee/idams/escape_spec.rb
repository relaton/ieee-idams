# frozen_string_literal: true

RSpec.describe Ieee::Idams::Escape do
  it "expands the five named entities" do
    expect(described_class.unescape_html("&amp;&lt;&gt;&quot;&apos;"))
      .to eq(%q(&<>"'))
  end

  it "expands the decimal and hex character references" do
    expect(described_class.unescape_html("&#39;&#x27;&#8211;&#x2013;"))
      .to eq("''––")
  end

  it "leaves an entity it does not know alone" do
    expect(described_class.unescape_html("&nbsp; &mdash; &amp;"))
      .to eq("&nbsp; &mdash; &")
  end

  it "leaves a bare ampersand alone" do
    expect(described_class.unescape_html("A & B")).to eq("A & B")
  end

  it "answers an empty string for nil" do
    expect(described_class.unescape_html(nil)).to eq("")
  end

  it "keeps its table shareable" do
    aggregate_failures do
      expect(described_class::NAMED_ENTITIES).to be_frozen
      expect(described_class::NAMED_ENTITIES.values).to all(be_frozen)
      expect(described_class::ENTITY).to be_frozen
    end
  end

  # The reason this module exists (relaton#902, relaton#904): CGI's class
  # variables and its non-shareable escape table raise Ractor::IsolationError
  # in a non-main Ractor, so a crawler's worker pool could not read a title at
  # all. The decoder itself has to be callable where the crawler calls it.
  if defined?(Ractor)
    it "decodes a title in a non-main Ractor" do
      # A worker Ractor resolves constants on its own: `described_class` is a
      # method of the example group, which the block cannot reach.
      ractor = Ractor.new("A &amp; B&#8211;C") do |raw|
        Ieee::Idams::Escape.unescape_html(raw) # rubocop:disable RSpec/DescribedClass
      end

      # Ractor#take is Ractor#value from Ruby 4.0 (the port refactor); the
      # suite runs on 3.4 beside it.
      title = Ractor.method_defined?(:value) ? ractor.value : ractor.take

      expect(title).to eq("A & B–C")
    end
  end
end

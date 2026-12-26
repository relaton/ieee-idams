# frozen_string_literal: true

require "open3"
require "rbconfig"

RSpec.describe Ieee::Idams::PubModel do # rubocop:disable Metrics/BlockLength
  subject { Ieee::Idams::Publication.from_xml(xml) }

  let(:xml) { File.read("spec/fixtures/00000003.xml") }

  context "normalized title" do
    let(:xml) { File.read("spec/fixtures/06658816.xml") }

    it do
      expect(subject.btitle).to eq [
        {
          content: "IEEE Standard for Electrical Safety Practices in Electrolytic Cell Line Working Zones",
          type: "title-main",
        },
        {
          content: "IEEE Standard for Electrical Safety Practices in Electrolytic Cell Line Working Zones - Redline",
          type: "main",
        },
      ]
    end
  end

  [nil, "", " \n\t", "\u00A0"].each do |blank_title|
    context "when the title is #{blank_title.inspect}" do
      before { subject.volume.article.title = blank_title }

      it "has no titles" do
        expect(subject.btitle).to eq []
      end
    end
  end

  it "unescapes the title when only ieee-idams is loaded" do
    script = <<~RUBY
      require "ieee-idams"
      article = Struct.new(:title).new("A &amp; B&trade;")
      publication = Ieee::Idams::PubModel.new
      publication.volume = Struct.new(:article).new(article)
      print publication.btitle.first[:content]
    RUBY
    stdout, stderr, = Open3.capture3(RbConfig.ruby, "-I", "lib", "-e", script)

    expect(stdout).to eq("A & B\u2122"), stderr
  end

  it "unescapes the title in a non-main Ractor", if: defined?(Ractor) do
    ractor = Ractor.new("A &amp; B&trade;") do |title|
      article = Struct.new(:title).new(title)
      publication = Ieee::Idams::PubModel.new # rubocop:disable RSpec/DescribedClass
      publication.volume = Struct.new(:article).new(article)
      publication.btitle
    end
    titles = Ractor.method_defined?(:value) ? ractor.value : ractor.take

    expect(titles).to eq [{ content: "A & B\u2122", type: "main" }]
  end

  it "normalized date" do
    expect(subject.bdate).to eq [
      { on: "1997-04-03", type: "created" },
      { on: "2019-04-26", type: "published" },
      { on: "1996-12-10", type: "issued" },
    ]
  end

  it "ISBN and DOI" do
    expect(subject.isbn_doi).to eq [
      { id: "978-0-7381-3142-9", type: "ISBN" },
      { id: "10.1109/IEEESTD.1997.3", type: "DOI" },
    ]
  end

  it "contributor name and address" do
    expect(subject.contrib_name_addr).to eq [
      "IEEE", [{ city: "New York", country: "USA", state: nil, street: [] }]
    ]
  end

  it "copyright" do
    expect(subject.copyright).to eq [[["IEEE"], "1997"]]
  end

  it "docstatus" do
    expect(subject.docstatus).to eq stage: "withdrawn"
  end

  it "link" do
    expect(subject.link).to eq ["https://ieeexplore.ieee.org/document/3"]
  end

  context "keyword" do
    let(:xml) { File.read("spec/fixtures/00035042.xml") }

    it do
      expect(subject.keyword).to eq ["Logic circuits", "Standards", "diagrams",
                                     "Logic functions"]
    end
  end

  it "ICS" do
    expect(subject.ics).to eq [{ code: "35.080", text: "Software" }]
  end

  it "editorial group" do
    expect(subject.editorialgroup).to eq [
      "Software &amp; Systems Engineering Standards Committee of the IEEE Computer Society",
    ]
  end

  it "standard modifier" do
    expect(subject.standard_modifier).to eq "Withdrawn"
  end

  context "document type" do
    it { expect(subject.doctype).to eq "standard" }

    context "redline" do
      let(:xml) { File.read("spec/fixtures/06658816.xml") }

      it { expect(subject.doctype).to eq "redline" }
    end
  end
end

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

  context "when only ieee-idams is loaded" do
    # `PubModel` is autoloaded, so the guard has to run after a title was
    # actually decoded: a `require "cgi/escape"` inside pub_model.rb is
    # invisible to a check that only loads the gem.
    let(:script) do
      <<~RUBY
        abort "CGI is preloaded" if defined?(CGI)
        require "ieee-idams"
        abort "loading the gem loads CGI" if defined?(CGI)
        article = Struct.new(:title).new("A &amp; B&trade;")
        publication = Ieee::Idams::PubModel.new
        publication.volume = Struct.new(:article).new(article)
        print publication.btitle.first[:content]
        abort "decoding a title loads CGI" if defined?(CGI)
      RUBY
    end

    let(:run) { Open3.capture3(RbConfig.ruby, "-I", "lib", "-e", script) }

    it "unescapes the title" do
      stdout, = run

      expect(stdout).to eq("A & B\u2122")
    end

    it "decodes it without CGI" do
      _, stderr, status = run

      expect(status.success?).to be(true), stderr
    end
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

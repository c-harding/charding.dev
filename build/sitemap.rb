#!/usr/bin/env ruby

require 'date'
require 'shellwords'

require_relative 'page'
require_relative 'write_if_changed'

class Entry
  def initialize(path, time)
    @path = path
    @time = time
  end

  attr_reader :path

  def to_xml
    <<~XML
      <url>
        <loc>#{@path}</loc>
        <lastmod>#{@time}</lastmod>
      </url>
    XML
  end
end

def to_xml entries
  <<~XML
    <?xml version="1.0" encoding="UTF-8"?>
    <urlset
      xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"
      xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
      xsi:schemaLocation="http://www.sitemaps.org/schemas/sitemap/0.9
          http://www.sitemaps.org/schemas/sitemap/0.9/sitemap.xsd">
    #{entries.map{|entry| entry.to_xml}.join ""}
    </urlset>
  XML
end

# The path a source file is served at: src/projects/index.html.haml -> projects/
def url_path(filename)
  filename.delete_prefix('src/').sub(/(?<=\.html)\..+$/, '').sub(/(^|\/)index\.html$/, '\1')
end

# The files that a page is made from: its source, and any listings that it shows
def sources(filename)
  return [filename] unless filename.end_with? '.haml'
  [filename, *Page.new(File.read(filename), filename.delete_suffix('.haml')).dependencies]
end

fqdn = ARGV[0]

begin
  fqdn ||= "https://#{File.read('src/CNAME').strip}/"
rescue Error::ENOENT
end

unless fqdn
  STDERR.puts 'Please provide the path to your site as an argument, such as '+
              'http://user.github.io/project/, as an argument, or create a '+
              'CNAME file at the root of your project.'
  exit 1
end

# Only tracked files, as the generated pages beside them have no history of their own
inputs = `git ls-files -z -- 'src/*.html' 'src/*.html.*'`.split("\0")

urlset = inputs.reject {|input| input.end_with? '.redirect' }.map do |input|
  date = `git log -1 --format=%cI -- #{sources(input).shelljoin}`.strip
  Entry.new(fqdn + url_path(input), date)
end

sitemap_path = 'src/sitemap.xml'

write_if_changed(sitemap_path, to_xml(urlset), log: true)

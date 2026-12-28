#!/usr/bin/env ruby

require_relative 'page'
require_relative 'write_if_changed'

class HamlParser
  def initialize(template_path)
    @template_path = template_path
    @template = haml_template(File.read(@template_path))

    @@singleton = self
  end

  def self.parse(*args)
    @@singleton.parse(*args)
  end

  def parse(input, output)
    begin
      page = Page.new(File.read(input), output).to_html(@template)

      write_if_changed(output, page, log: true)
    rescue => error
      STDERR.puts "Cannot process #{input}"
      STDERR.puts $!
      STDERR.puts error.backtrace if ENV["DEBUG"]
      STDERR.puts
    end
  end
end

def build_redirect(input, output)
  redirect, title = File.readlines(input)
  html = <<~HTML
    <!DOCTYPE html>
    <html><head>
        <meta http-equiv="refresh" content="0; url=#{redirect}" />
        <title>#{title}</title>
    </head><body></body></html>
  HTML
  write_if_changed(output, html, log: true)
end

HamlParser.new "template.haml"

def parse(input)
  output, extension = input.match(/^(.+)\.([^\.]*)$/).captures
  case extension
  when "haml"
    HamlParser.parse input, output
  when "html"
    return
  when "redirect"
    build_redirect input, output
  else
    STDERR.puts "Unable to compile #{input}: unrecogmised extension"
  end
  parse output
end

def files(&block)
  if ARGV.empty?
    Dir.glob '**/*.html.*' do |path|
      block[path]
    end
  else
    Dir.glob ARGV do |path|
      if path.match? /\.html\.(.*)$/
        block[path]
      else
        STDERR.puts "Not an HTML file: #{path}"
      end
    end
  end
end

files do |input|
  parse input
end

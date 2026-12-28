require_relative '../site.rb'

class Page
  def initialize(haml, output)
    @regions = {}
    @overwritten_regions = []
    @unused_regions = []
    @output = output
    @dependencies = []
    @content = haml_template(haml).render(self)
  end

  # The other files whose contents this page shows, recorded as it renders
  attr_reader :dependencies

  # Helpers call this for each file they read, so that the sitemap can date the page by it
  def depends_on(file)
    @dependencies << file
  end

  # Run a template block, returning what it renders rather than adding it to the page.
  def capture
    outer_buffer = @haml_buffer
    @haml_buffer = +''
    yield
    @haml_buffer
  ensure
    @haml_buffer = outer_buffer
  end

  def content_for region
    @overwritten_regions << region if @regions.key? region
    @regions[region] = capture { yield }
    @unused_regions << region
  end

  def [](region)
    @unused_regions.delete region
    @regions[region]
  end

  def path
    @output.sub(/^src\//, '').sub(/(^|\/)index\.html$/, '\1')
  end

  def parent
    path.sub(/[^\/]*\/?$/, "")
  end

  def link_to(url, classes=[])
    current = url == "/" ? path.empty? : "/#{path}".start_with?(url)
    classes = ["this"] + classes if current
    # Haml renders an empty class list as class='', so leave it out
    classes.empty? ? {href: url} : {href: url, class: classes}
  end

  def to_html(template)
    begin
      html = template.render self do |region|
        if region.nil?
          @content
        else
          self[region]
        end
      end
    rescue NameError => e
      raise e
      raise NameError.new("File #{@output} contains a reference to the unknown variable #{e.name}.", e.name)
    end
    unless @overwritten_regions.empty?
      STDERR.puts "The following regions were overwritten: #{@overwritten_regions.join ", "}"
    end
    unless @unused_regions.empty?
      STDERR.puts "The following regions were never used: #{@unused_regions.join ", "}"
    end
    html
  end
end

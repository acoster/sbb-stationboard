# frozen_string_literal: true

require_relative 'support/connections'

# Run with `trmnlp test` (add `--report report` for a page of every screen it drew).
# Docs: https://github.com/usetrmnl/trmnlp#testing-plugins
RSpec.describe 'Swiss transit connections' do
  let(:mocks) { Connections.mocks }
  let(:now) { Connections::NOW }
  let(:custom_fields) do
    { 'board_title' => 'Connections', 'route_1_from' => '8503000', 'route_1_to' => '8500010',
      'route_2_from' => '', 'route_2_to' => '', 'route_3_from' => '', 'route_3_to' => '' }
  end

  # Every view on OG (1- and 2-bit), OG portrait, X and X portrait: no page errors, no overlapping or cut
  # text, content kept in dark mode, a failing API, and every select and boolean option.
  it_behaves_like 'a publishable recipe'

  def draw(view: 'full', device: 'og_plus', orientation: :landscape, **fields)
    trmnl.render(view:, device:, orientation:, mocks:, now:, custom_fields: custom_fields.merge(fields))
  end

  # The rendered page is a static copy, so visibility comes from the live browser: the Framework hides the rows
  # that don't fit with display: none, and the OG portrait rules hide columns from the stylesheet.
  def visible_rows(screen) = screen.all('tr.sb-row').first(visible_row_count(screen))
  def visible_row_count(screen) = screen.evaluate("[...document.querySelectorAll('tr.sb-row')].filter(r => r.offsetParent).length")
  def shown?(screen, selector) = screen.evaluate("[...document.querySelectorAll('#{selector}')].some(e => e.offsetParent)")
  def cell_text(row, selector) = row.find(selector).text.tr("\u00a0", " ").strip
  # The line as written: the badge's alt text, or the text where there is no badge
  def line_of(row) = row.first('.col-lineno img', minimum: 0)&.[]('alt') || cell_text(row, '.col-lineno')
  def badge_of(row) = row.first('.col-lineno img', minimum: 0)&.[]('src')&.[](%r{/icons/([\w-]+)\.svg}, 1)

  describe 'connections' do
    it 'lists the route in departure order with departure and arrival times' do
      rows = visible_rows(draw)
      expect(rows.first).to have_text('21:59').and have_text('22:52').and have_text('Basel SBB')
      expect(rows[1]).to have_text('22:14')
    end

    it 'shows the line, not the train number' do
      expect(visible_rows(draw).first(3).map { line_of(it) }).to eq(%w[32 IR37 IC1])
    end

    it 'shows only the category for trains without a line' do
      screen = draw('route_1_from' => '8500010', 'route_1_to' => '8768600')
      expect(visible_rows(screen).map { line_of(it) }).to eq(%w[TGV TER TGV EC IC61])
    end

    it 'draws trains with the SBB line badges and other lines as text' do
      screen = draw('route_1_from' => '8500010', 'route_1_to' => '8768600')
      expect(visible_rows(screen).map { badge_of(it) }).to eq(%w[tgv ter tgv ec ic-61])
      night = visible_rows(draw('route_1_to' => '8503110'))
      expect(night.map { badge_of(it) }).to eq(['s-5', 's-15', nil, 's'])
      expect(cell_text(night[2], '.col-lineno')).to eq('N12')
    end

    it 'falls back to the text when a badge cannot be loaded' do
      screen = draw
      shown = screen.evaluate(<<~JS)
        (() => {
          document.querySelectorAll('.col-lineno img').forEach(img => img.dispatchEvent(new Event('error')));
          return [...document.querySelectorAll('tr.sb-row')].slice(0, 3)
            .map(r => r.querySelector('.col-lineno').innerText.trim());
        })()
      JS
      expect(shown).to eq(%w[32 IR37 IC1])
    end

    it 'shows the Swiss public transport pictogram for each kind of vehicle' do
      screen = draw('route_1_from' => '8505000', 'route_1_to' => '8508456')
      shown = visible_rows(screen).map { it.find('.col-sym img')['data-pictogram'] }
      expect(shown).to eq(Connections::MODES.values)
    end

    it 'shows the platform, inverted when it has changed, and none at stops without one' do
      rows = visible_rows(draw)
      expect(rows.first(4).map { cell_text(it, '.col-platform') }).to eq(['', '43/44', '14', '7CD'])
      expect(rows[2]).to have_css('.col-platform .label--inverted')
      expect(rows[1]).to have_no_css('.col-platform .label--inverted')
    end

    it 'shows delays, short in the narrow views' do
      expect(cell_text(visible_rows(draw)[1], '.col-delay')).to eq('+3 min')
      expect(visible_rows(draw(view: 'quadrant'))[1].find('.col-delay').text).to start_with('+3')
    end

    it 'counts the changes after the destination' do
      expect(visible_rows(draw)[2]).to have_text('Basel SBB (1 change)')
      expect(visible_rows(draw)[4]).to have_text('Basel SBB (2 changes)')
    end

    it 'drops connections with changes when direct only is on' do
      screen = draw('direct' => 'true')
      expect(screen).to have_no_text('change')
      expect(visible_rows(screen).first).to have_text('21:59')
    end

    it 'hides connections leaving sooner than the minimum departure offset' do
      expect(visible_rows(draw('minDepartureOffset' => '10')).first).to have_text('22:14')
    end

    it 'shows the origin when routes start at different stations' do
      screen = draw('route_2_from' => '8591209', 'route_2_to' => '8503000')
      expect(screen).to have_text('Zürich HB – Basel SBB').and have_text('Zürich, Im Hagacker – Zürich HB')
    end

    it 'hides and abbreviates words in station names' do
      screen = draw('target_hidewords' => 'SBB', 'target_abbreviations' => 'Basel=BS')
      expect(cell_text(visible_rows(screen).first, '.col-linie')).to eq('BS')
    end

    it 'says so when no route is configured' do
      expect(draw('route_1_from' => '', 'route_1_to' => '')).to have_text('No route configured.')
    end
  end

  # The mocks answer whatever fields the URL asks for, so check the polling URLs themselves: one per route,
  # each asking for every field the plugin reads. A broken fields[] parameter makes the API drop that field.
  describe 'polling' do
    FIELDS = %w[
      connections/from/departure connections/from/prognosis/departure connections/from/station/name
      connections/from/platform connections/from/prognosis/platform connections/to/station/name
      connections/to/arrival connections/to/prognosis/arrival connections/transfers
      connections/sections/journey/category connections/sections/journey/number connections/sections/journey/name
    ].freeze
    URLS = YAML.load_file(File.join(__dir__, '..', 'src', 'settings.yml'))['polling_url'].lines.map(&:strip)

    it 'polls one URL per route' do
      expect(URLS.size).to eq(3)
      URLS.each_with_index { |url, i| expect(url).to include("from={{route_#{i + 1}_from}}&to={{route_#{i + 1}_to}}") }
    end

    URLS.each_with_index do |url, i|
      it "asks for exactly the fields the plugin reads for route #{i + 1}" do
        params = url.split('?', 2).last.split('&')
        fields = params.filter_map { it.delete_prefix('fields[]=') if it.start_with?('fields[]=') }
        expect(params - params.grep(/\A(from|to|limit)=/)).to all(match(%r{\Afields\[\]=connections/[a-z/]+\z}))
        expect(fields).to match_array(FIELDS)
      end
    end
  end

  describe 'fitting the screen' do
    it 'shows more connections on X than on OG' do
      expect(visible_row_count(draw(device: 'v2'))).to be > visible_row_count(draw)
    end

    it 'drops the rows that do not fit without an "And N more" line' do
      screen = draw(view: 'quadrant')
      expect(visible_row_count(screen)).to be_between(1, 15)
      expect(screen).to have_no_text(/And \d+ more/)
    end

    # Two routes give 18 connections, more than any view holds, so every view drops rows.
    TRMNLP::Testing::PUBLISHABLE_RECIPE_VIEWS.product(TRMNLP::Testing::PUBLISHABLE_RECIPE_SCREENS).each do |view, screen|
      it "ends the #{view} view on a whole row above the title bar on #{TRMNLP::Testing.screen_name(screen)}" do
        page = draw(view:, **screen, 'route_2_from' => '8591209', 'route_2_to' => '8503000')
        gap = page.evaluate(<<~JS)
          (() => {
            const rows = [...document.querySelectorAll('tr.sb-row')].filter(r => r.offsetParent);
            return document.querySelector('.title_bar').getBoundingClientRect().top -
                   rows[rows.length - 1].getBoundingClientRect().bottom;
          })()
        JS
        expect(gap).to be >= 0
      end
    end

    TRMNLP::Testing::PUBLISHABLE_RECIPE_VIEWS.product(TRMNLP::Testing::PUBLISHABLE_RECIPE_SCREENS).each do |view, screen|
      it "draws line badges, line numbers and platforms whole in the #{view} view on #{TRMNLP::Testing.screen_name(screen)}" do
        page = draw(view:, **screen, 'route_1_to' => '8503110', 'route_2_from' => '8500010', 'route_2_to' => '8768600')
        clipped = page.evaluate(<<~JS)
          (() => {
            const rows = [...document.querySelectorAll('tr.sb-row')].filter(r => r.offsetParent);
            const texts = rows.flatMap(r => [...r.querySelectorAll('.col-lineno .sb-clip, .col-platform .sb-fit')])
              .filter(s => s.offsetParent && s.scrollWidth > s.clientWidth).map(s => s.textContent);
            const badges = rows.map(r => r.querySelector('.col-lineno img')).filter(Boolean).filter(img => {
              const cell = img.closest('td');
              const right = cell.getBoundingClientRect().right - parseFloat(getComputedStyle(cell).paddingRight);
              return img.getBoundingClientRect().right > right + 0.5;
            }).map(img => img.alt);
            return texts.concat(badges);
          })()
        JS
        expect(clipped).to be_empty
      end
    end

    ROW_HEIGHT = "document.querySelector('tr.sb-row').getBoundingClientRect().height"

    TRMNLP::Testing::PUBLISHABLE_RECIPE_VIEWS.product([{ device: 'og_plus' }, { device: 'v2', orientation: :portrait }])
                                           .each do |view, screen|
      it "keeps rows at their height with few connections in the #{view} view on #{TRMNLP::Testing.screen_name(screen)}" do
        few = draw(view:, **screen, 'route_1_to' => '8503110').evaluate(ROW_HEIGHT)
        many = draw(view:, **screen).evaluate(ROW_HEIGHT)
        expect(few).to be_within(1).of(many)
      end
    end

    # The narrow views give the route less room on X portrait, where they also show the platform
    %w[full half_horizontal].each do |view|
      it "draws route names whole in the #{view} view on X portrait" do
        page = draw(view:, device: 'v2', orientation: :portrait, 'route_1_to' => '8503110')
        cut = page.evaluate(<<~JS)
          [...document.querySelectorAll('tr.sb-row .col-linie .sb-ellipsis')]
            .filter(s => s.offsetParent && s.scrollWidth > s.clientWidth).map(s => s.textContent)
        JS
        expect(cut).to be_empty
      end
    end

    %w[full half_horizontal half_vertical quadrant].each do |view|
      it "keeps the #{view} view inside its bounds on OG portrait" do
        expect(draw(view:, orientation: :portrait)).to have_no_overflow
      end
    end
  end

  describe 'narrow views' do
    %w[half_vertical quadrant].each do |view|
      it "drop the icon column and show the platform in #{view}" do
        screen = draw(view:)
        expect(shown?(screen, 'td.col-sym')).to be(false)
        expect(shown?(screen, 'td.col-platform')).to be(true)
        expect(shown?(screen, 'th .sb-long')).to be(true)
      end

      it "shorten the headers and keep the platform in #{view} on X portrait" do
        screen = draw(view:, device: 'v2', orientation: :portrait)
        expect(shown?(screen, 'th .sb-short')).to be(true)
        expect(shown?(screen, 'th .sb-long')).to be(false)
        expect(shown?(screen, 'td.col-platform')).to be(true)
      end

      it "shorten the headers and drop the platform in #{view} on OG portrait" do
        screen = draw(view:, orientation: :portrait)
        expect(shown?(screen, 'th .sb-short')).to be(true)
        expect(shown?(screen, 'td.col-sym')).to be(false)
        expect(shown?(screen, 'td.col-platform')).to be(false)
      end
    end
  end
end

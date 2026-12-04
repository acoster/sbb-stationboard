# frozen_string_literal: true

# Canned answers from transport.opendata.ch's connections endpoint, in the shape the plugin asks for
# with its fields[] filters. Times are in Swiss winter time (+01:00).
module Connections
  ZONE = '+01:00'
  # 21:55 in Zurich: the clock the specs freeze, four minutes before the first departure.
  NOW = '2026-12-03T20:55:00Z'

  module_function

  def time(text) = Time.new(*text.split(/[- :]/).map(&:to_i), 0, ZONE)

  def iso(time) = time&.strftime('%Y-%m-%dT%H:%M:%S%z')

  # One connection. legs are [category, number, name] triples, name being the train number (the API
  # repeats it as number when the journey has no line); changes = legs - 1 unless given. new_platform is
  # the expected platform when it has changed.
  def connection(from:, to:, departs:, arrives:, legs:, delay: 0, transfers: legs.size - 1, platform: nil,
                 new_platform: nil)
    departure = time(departs)
    {
      from: {
        departure: iso(departure),
        platform:,
        prognosis: { departure: delay.zero? ? nil : iso(departure + (delay * 60)), platform: new_platform },
        station: { name: from }
      },
      to: { arrival: iso(time(arrives)), prognosis: { arrival: nil }, station: { name: to } },
      transfers:,
      sections: legs.map { |category, number, name| { journey: { category:, number:, name: } } }
    }
  end

  # Sixteen connections (the API's maximum) from Zürich HB to Basel SBB, one every 15 minutes from 21:59:
  # a bus without a platform, a 3-minute delay, a changed platform (13 to 14), and connections with one and
  # two changes.
  def zurich_to_basel
    legs = [[%w[B 32 000103]], [%w[IR 37 002252]], [%w[IC 1 000704], %w[S 3 018317]], [%w[IR 36 001956]],
            [%w[RE 37 004112], %w[S 1 015117], %w[IR 16 002158]]]
    platforms = [nil, '43/44', '13', '7CD', '31']
    first = time('2026-12-03 21:59')
    connections = 16.times.map do |i|
      departs = first + (i * 15 * 60)
      leg = legs[i % legs.size]
      connection(from: 'Zürich HB', to: 'Basel SBB', departs: departs.strftime('%Y-%m-%d %H:%M'),
                 arrives: (departs + (53 * 60)).strftime('%Y-%m-%d %H:%M'), legs: leg, delay: i == 1 ? 3 : 0,
                 platform: platforms[i % platforms.size], new_platform: i == 2 ? '14' : nil)
    end
    { connections: }
  end

  # Two connections from another origin, to check that the origin is shown when routes differ.
  def hagacker_to_zurich
    { connections: [
      connection(from: 'Zürich, Im Hagacker', to: 'Zürich HB', departs: '2026-12-03 22:01',
                 arrives: '2026-12-03 22:14', legs: [%w[T 10]]),
      connection(from: 'Zürich, Im Hagacker', to: 'Zürich HB', departs: '2026-12-03 22:11',
                 arrives: '2026-12-03 22:24', legs: [%w[T 10]])
    ] }
  end

  # Late connections from Zürich HB as the API sends them: S-Bahn lines, a night bus whose line has no SBB
  # badge, and the last S-Bahn, which has no line (number repeats the train number), so it shows as "S".
  def night_trains
    { connections: [
      connection(from: 'Zürich HB', to: 'Rapperswil SG', departs: '2026-12-03 22:24', arrives: '2026-12-03 22:58',
                 legs: [%w[S 5 018585]], platform: '43/44'),
      connection(from: 'Zürich HB', to: 'Jona', departs: '2026-12-03 22:39', arrives: '2026-12-03 23:12',
                 legs: [%w[S 15 019587]], platform: '43/44', new_platform: '41/42'),
      connection(from: 'Zürich HB', to: 'Rapperswil SG', departs: '2026-12-03 22:45', arrives: '2026-12-03 23:40',
                 legs: [%w[B N12 001234]]),
      connection(from: 'Zürich HB', to: 'Rapperswil SG', departs: '2026-12-04 00:24', arrives: '2026-12-04 00:58',
                 legs: [%w[S 019093 019093]], platform: '7CD')
    ] }
  end

  # Trains from Basel SBB with numbers as the API sends them: the train number repeated as number when
  # there is no line (TGV and TER "009218"), an SNCF code ("071B"), and a line (IC "61").
  def basel_to_paris
    legs = [%w[TGV 009218 009218], %w[TER 096104 096104], %w[TGV 071B 005521], %w[EC 000013 000013],
            %w[IC 61 000607]]
    { connections: legs.each_with_index.map do |leg, i|
      connection(from: 'Basel SBB', to: 'Paris Gare de Lyon', departs: "2026-12-03 22:#{10 + (i * 10)}",
                 arrives: '2026-12-04 01:30', legs: [leg], platform: '33')
    end }
  end

  # One connection for each kind of vehicle, with the categories the API uses (GB gondola, PB aerial
  # cableway, FUN funicular, CC cog railway, M metro, BAT ship).
  MODES = { 'IC' => 'train', 'T' => 'tram', 'B' => 'bus', 'EV' => 'bus', 'M' => 'metro', 'BAT' => 'ship',
            'FUN' => 'funicular', 'CC' => 'cog', 'PB' => 'cableway', 'GB' => 'gondola', 'SL' => 'chairlift' }.freeze

  def every_mode
    { connections: MODES.keys.each_with_index.map do |category, i|
      connection(from: 'Luzern', to: 'Pilatus Kulm', departs: "2026-12-03 22:#{10 + (i * 4)}",
                 arrives: '2026-12-03 23:59', legs: [[category, (i + 1).to_s, "00#{i}"]])
    end }
  end

  BASE = 'https://transport.opendata.ch/v1/connections'

  # Mocks for every request the plugin makes: the routes above, and an empty list for the unconfigured
  # routes it still polls (from=&to=).
  def mocks
    {
      "#{BASE}?from=8503000&to=8500010*" => { json: zurich_to_basel },
      "#{BASE}?from=8591209&to=8503000*" => { json: hagacker_to_zurich },
      "#{BASE}?from=8503000&to=8503110*" => { json: night_trains },
      "#{BASE}?from=8500010&to=8768600*" => { json: basel_to_paris },
      "#{BASE}?from=8505000&to=8508456*" => { json: every_mode },
      "#{BASE}*" => { json: { connections: [] } }
    }
  end
end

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

  # One connection. legs are [category, number] pairs; changes = legs - 1 unless given.
  def connection(from:, to:, departs:, arrives:, legs:, delay: 0, transfers: legs.size - 1)
    departure = time(departs)
    {
      from: {
        departure: iso(departure),
        prognosis: { departure: delay.zero? ? nil : iso(departure + (delay * 60)) },
        station: { name: from }
      },
      to: { arrival: iso(time(arrives)), prognosis: { arrival: nil }, station: { name: to } },
      transfers:,
      sections: legs.map { |category, number| { journey: { category:, number: } } }
    }
  end

  # Sixteen connections (the API's maximum) from Zürich HB to Basel SBB, one every 15 minutes from 21:59:
  # a bus whose number comes with leading zeros, a 3-minute delay, and connections with one and two changes.
  def zurich_to_basel
    legs = [[['B', '000402']], [%w[IR 37]], [%w[IC 1], %w[S 3]], [%w[IR 36]], [%w[RE 37], %w[S 1], %w[IR 16]]]
    first = time('2026-12-03 21:59')
    connections = 16.times.map do |i|
      departs = first + (i * 15 * 60)
      leg = legs[i % legs.size]
      connection(from: 'Zürich HB', to: 'Basel SBB', departs: departs.strftime('%Y-%m-%d %H:%M'),
                 arrives: (departs + (53 * 60)).strftime('%Y-%m-%d %H:%M'), legs: leg, delay: i == 1 ? 3 : 0)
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

  # Night trains from Zürich HB, whose six-character line numbers (S19093) are the longest in the data.
  def night_trains
    { connections: [
      connection(from: 'Zürich HB', to: 'Rapperswil SG', departs: '2026-12-03 22:24', arrives: '2026-12-03 23:08',
                 legs: [%w[S 19093]]),
      connection(from: 'Zürich HB', to: 'Jona', departs: '2026-12-03 22:24', arrives: '2026-12-03 23:04',
                 legs: [%w[S 19093]]),
      connection(from: 'Zürich HB', to: 'Rapperswil SG', departs: '2026-12-03 22:39', arrives: '2026-12-03 23:22',
                 legs: [%w[S 16]])
    ] }
  end

  # Long-distance trains from Basel SBB, with numbers as the API sends them: padded with zeros ("009218"),
  # with a letter after the digits ("071B"), or with the category written in front ("ICE 0073").
  def basel_to_paris
    legs = [['TGV', '009218'], ['EC', '000013'], ['ICE', '000073'], ['ICE', 'ICE 0073'], ['TGV', '071B']]
    { connections: legs.each_with_index.map do |leg, i|
      connection(from: 'Basel SBB', to: 'Paris Gare de Lyon', departs: "2026-12-03 22:#{10 + (i * 10)}",
                 arrives: '2026-12-04 01:30', legs: [leg])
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
      "#{BASE}*" => { json: { connections: [] } }
    }
  end
end

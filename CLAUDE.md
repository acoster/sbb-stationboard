# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a **TRMNL plugin** that displays the next live Swiss public transport connections (trains, trams, buses, ships, cable cars) for up to three user-defined routes on e-ink displays. The plugin polls the `connections` endpoint of the Swiss OpenData Transport API once per route and renders a merged list using Liquid templates with embedded JavaScript and CSS.

**Key characteristics:**
- Template-based architecture (Liquid templating language)
- Client-side JavaScript for data processing and rendering
- No build system - templates are deployed directly to TRMNL
- Four layout variants for different screen configurations

## Architecture

Plugin files live in `src/` (the layout trmnlp expects). Paths below are relative to `src/`.

### Core Components

**settings.yml** - Plugin configuration and metadata
- Defines custom fields (routes, display options)
- Configures polling strategy (one GET URL per route to transport.opendata.ch, newline-separated)
- Sets refresh interval (15 seconds)
- Contains plugin metadata and help text
- `id: 558553` is the TRMNL private plugin that `trmnlp push` updates; don't remove it

**shared.liquid** - Common code shared across all layouts
- Liquid: reads all custom fields; assigns `board_title` for the layouts
- `CONFIG` object (settings, via Liquid `json` filter) and `ROUTE_RESPONSES` (`IDX_0`..`IDX_2`)
- JavaScript helper functions (isBlank, parseCsv, esc, toInt, parseDate)
- Pictograms and category mapping (`PICTOGRAMS`, `pictogramFor`, `getLineSymbol`)
- Text processing utilities (cleanTarget, formatLineNumber)
- collectConnections() - merges, de-duplicates and sorts connections from all routes
- Main rendering function (renderDepartures) - parameterized for a row cap and optional extra label classes
- Common CSS: a few `sb-*` classes for the table, rows and pictograms; time, column alignment. Page layout and the title bar come from the Framework, not custom CSS

**Layout Templates** (*.liquid files)
- `full.liquid` - Full screen layout
- `half_horizontal.liquid` - Half screen horizontal layout
- `half_vertical.liquid` - Half screen vertical layout
- `quadrant.liquid` - Quarter screen layout

### Template Structure

Each layout file contains:

1. **HTML structure**
   - `<div class="layout layout--col layout--top">` with the table (`data-table-limit="true"`, `data-table-overflow-counter="false"`) inside a plain `<div class="h--full">`, then the `title_bar` after it (not inside a custom wrapper)
   - The `h--full` wrapper matters: the table limit budgets the height of the table's parent, and `.layout` has 10px padding in the half and quadrant views, so without it the last row ran under the title bar. The table itself has no `h--full`, so with few connections the rows keep their height instead of stretching
   - The Framework drops rows that don't fit the screen, so the row count adapts to OG and X; the "And N more" line is turned off (it would cost a row)
   - Transport type icon column (full and half horizontal only), line, route ("Route": destination, with origin when routes differ), departure time ("Departs"), delay, departure platform ("Pl.", inverted when changed), arrival time ("Arrives", expected when forecast)
   - Title bar with "Live connections" (full and half horizontal only), `{{ board_title }}` and timestamp
   - No screen-reader markup: TRMNL sends a PNG to the display, so hidden text is never read

2. **Layout-specific CSS**
   - Column widths (different for each layout variant)
   - CSS variable --gap-45 (spacing between columns)

3. **Layout-specific JavaScript**
   - Only the `renderDepartures(40, …)` call (40 is a cap, not the visible count; half vertical and quadrant pass `{ shortDelay: true }`); settings and data come from `shared.liquid`

### Data Flow

1. TRMNL automatically prepends `shared.liquid` to each layout file
2. TRMNL polls one `https://transport.opendata.ch/v1/connections?from=…&to=…` URL per route (3 URLs)
3. Each response is exposed to Liquid as `IDX_0`, `IDX_1`, `IDX_2`
4. `shared.liquid` injects them into `ROUTE_RESPONSES` (`{{ IDX_0 | json }}` etc.) and settings into `CONFIG`
5. JavaScript merges connections from configured routes, de-duplicates, sorts and filters by time
6. HTML table is dynamically rendered in `#departures-body`

## Key Features

**Routes**
- Up to three routes (from → to); route 1 required, 2 and 3 optional
- Unconfigured routes are ignored even though their URL is still polled
- Optional direct-only mode, filtered on the device (`transfers > 0` is dropped); the connections endpoint has no direct parameter
- When routes start at different stations, the origin is shown before the destination

**Display Customization**
- Hide words in station names (e.g., remove "Zürich" or "Bahnhof")
- Abbreviate station words (e.g., "Bahnhof=Bhf.")
- Line: the category and line (IC1, IR37, bus 32); only the category when the journey has no line (TGV, TER, EC, the last S-Bahn at night), see `formatLineNumber()`. Trains are drawn with SBB's line badges (see Line badges below), other lines as text
- Platform of the first leg, the expected one inverted when it has changed; empty at most bus and tram stops
- Swiss public transport pictograms from SBB, chosen from the API category (see Add a transport pictogram)

**Time Handling**
- Minimum departure offset: hide connections whose expected departure is less than N minutes away
- Delay display: shows +/- minutes from scheduled time
- Swiss timezone (Europe/Zurich) for all time rendering

**Layout Variants**
- **full.liquid**, **half_horizontal.liquid**: default size on OG; `lg:title--large` headers and `lg:label--large` rows on X
- **half_vertical.liquid**, **quadrant.liquid**: `title--small` headers (`lg:title--base` on X), tighter columns

## Configuration Reference

### Route Configuration

Each route has a `route_N_from` and `route_N_to` field. Station IDs are the most reliable value; users look them up on the station ID lookup page (https://acoster.github.io/sbb-stationboard/, source `docs/index.html`, served by GitHub Pages from `/docs` on `main`). It calls the API directly from the browser:
```
https://transport.opendata.ch/v1/locations?type=station&query=Basel
```

Common station IDs:
- Zürich HB: `8503000`
- Zürich, Im Hagacker: `8591209`

Values are inserted into the polling URL as-is (not URL-encoded), so names with spaces may fail.

### Custom Fields

- `board_title` - title bar text (default "Connections")
- `route_N_from`, `route_N_to` (N = 1..3) - routes
- `direct` (boolean; `1`/`yes`/`ja` also accepted) - direct connections only, applied in `collectConnections()`
- `minDepartureOffset` - minutes
- `target_hidewords` (comma-separated) - words to remove from station names; won't remove if part of an "X Y Bahnhof" pattern
- `target_abbreviations` (comma-separated `FullWord=Abbr` pairs)

## Development Workflow

### Making Changes

1. **For common functionality changes**: Edit `shared.liquid`
   - Helper functions, icon mapping, text processing, rendering logic
   - Changes automatically apply to all 4 layouts

2. **For layout-specific changes**: Edit the specific layout file
   - HTML structure, column widths, label classes
   - Only affects that particular layout variant

3. Preview locally with `trmnlp serve` (sample settings in `.trmnlp.yml`) and run `trmnlp lint` and `trmnlp test`; trmnlp needs Ruby 4.0+ or Docker
   - Tests live in `tests/plugin_spec.rb` (RSpec, rendered in Firefox with mocked APIs and a frozen clock); `tests/support/connections.rb` holds the canned API answers and the clock (21:55 in Zurich)
   - The mocks answer whatever `fields[]` the URL asks for, so a spec checks the polling URLs in `settings.yml` themselves: add new fields there and to `FIELDS` in the spec
   - `it_behaves_like 'a publishable recipe'` draws every view on OG, OG portrait, X and X portrait and checks for page errors, overlapping or cut text and dark mode; the other specs check content (line numbers, delays, filters) and layout (row counts, OG portrait headers)
   - `trmnlp test --report report` writes a page with every screen drawn (`report/` is git-ignored); CI runs the tests on every PR and uploads that report
4. Merging to `main` deploys via `.github/workflows/trmnl.yml` (`trmnlp push --force`, `TRMNL_API_KEY` secret) once lint and tests pass
5. Changes take effect on next polling cycle (15 seconds)

### Adding New Features

When modifying the JavaScript:
- **Common functions go in shared.liquid** (helper functions, icon mapping, etc.)
- **Layout-specific code goes in layout files** (the renderDepartures call)
- Settings: read them from `CONFIG`; add new fields to the `CONFIG` object in `shared.liquid`
- Helper functions: `isBlank()`, `parseCsv()`, `esc()`, `toInt()`, `parseDate()`
- Category mapping: `mapCategoryToGroup()` converts types to groups
- Pictograms: `getLineSymbol()` draws the SBB pictogram that `pictogramFor()` picks for the category
- Main rendering: `renderDepartures(maxRows, labelClasses?, options?)` - called from each layout; `labelClasses` are extra Framework classes added to every row label (e.g. `'lg:label--large'`); `options.shortDelay` shows delays as `+3` instead of `+3 min` (half vertical and quadrant); OG portrait always shows `+3` (the ` min` is an `sb-unit` span hidden there)

### Layout Adjustments

Column widths are defined in CSS variables:
- Full screen: `col-linie: 33%`, `col-abfahrt: 15%`, `col-delay: 13%`, `col-platform: 9%`, `col-arrival: 15%`
- Half vertical and quadrant: no icon column (`col-sym` hidden), `col-lineno: 16%`, `col-linie: 26%`, `col-abfahrt: 17%`, `col-delay: 11%`, `col-platform: 15%`, `col-arrival: 15%`
- Portrait: full and half horizontal switch to `Dep.`/`Arr.` headers (`sb-long`/`sb-short` spans) and `+3` delays on OG (`.screen--portrait:not(.screen--lg)`, ~460px wide) and widen the line and platform columns on X (`.screen--lg.screen--portrait`). Half vertical and quadrant use `Dep.`/`Arr.` in portrait on both devices (`.screen--portrait`); on OG (~205px wide) they also drop the platform column and use `portrait:label--small` rows
- Line and platform columns must fit the line badges (59 x 20, drawn 14-20px high) and platforms such as "43/44" (also inverted when changed); a spec checks every view and screen

Text sizes use Framework classes only (`title--small`, `label--small`, `label--large`, ...), with `lg:` variants for TRMNL X (https://trmnl.com/framework/docs/3.4/element_sizes). Classes such as `label--big` don't exist and fail `trmnlp lint`.

Styling rules for `trmnlp lint`:
- At most 6 inline CSS properties across all markup: put styles in `sb-*` classes in `shared.liquid` (or the layout's `<style>` block), not `style="…"`
- Don't redo Framework layout in custom CSS (flex wrappers, title bar positioning, page padding); use `layout`, `title_bar` and the table classes
- Yes/no settings must be `field_type: boolean`, not selects
- `image_links_reachable` is ignored in `.trmnlp.yml`, because the line badge URLs are built at render time

### Common Tasks

**Change how many connections are shown:**
- The visible count follows the screen: the table's `data-table-limit="true"` hides rows that don't fit
- `renderDepartures(40, …)` only caps how many rows are rendered; the API returns at most `limit` (16, the API maximum) connections per route, so a single route can't show more than 16. `page` doesn't help: the API cuts every page out of the first 16 connections after the requested time

**Add a transport pictogram:**
- Use SBB's public transport pictograms (https://digital.sbb.ch/en/foundation/assets/pictos/, files at `https://icons.app.sbb.ch/picto/<name>.svg`, the `-right` variants)
- Paste the SVG unchanged into `PICTOGRAMS` in `shared.liquid` and add the API categories to `CATEGORY_PICTOGRAMS` (or `TRAIN_CATEGORIES`)
- Their rights of use (https://digital.sbb.ch/en/foundation/brand/copyrights/) allow public transport projects in Switzerland but no changes and no commercial use: don't recolour them, don't add `image--adaptive` (it inverts them in dark mode), and don't use SBB's UI icons or logo, which are reserved for SBB
- API categories: trains (IC, IR, S, RE, …), T tram, B bus, M metro, BAT ship, FUN funicular, CC cog railway, PB aerial cableway, GB gondola, SL chair lift; anything else gets the bus

**Line badges:**
- `lineBadge()` maps a train line to SBB's product badge (`ic-1`, `s-16`, `tgv`; catalogue https://digital.sbb.ch/en/foundation/assets/fpl/), drawn from `https://icons.app.sbb.ch/icons/<name>.svg`. `NUMBERED_BADGES` and `CATEGORY_BADGES` list the badges that exist (lines 1-99 for most categories); anything else, and every bus, tram and metro line, stays text
- `lineHtml()` writes the badge followed by the hidden text, and the image's `onerror` shows the text if the badge can't be loaded
- Same rights of use as the pictograms: don't recolour or invert them. The S and RE badges are transparent inside, so `.sb-badge` puts them on white (also in dark mode)

**Modify time format:**
- Edit `shared.liquid`:
  - Update `timeOptions` object in `renderDepartures()` function
  - Currently: `'de-CH'`, 24-hour format

**Adjust column spacing:**
- Edit the specific layout file:
  - Modify `--gap-45` CSS variable (controls space between Departs and Delay columns)
  - Different layouts can have different spacing

**Add new helper function:**
- Edit `shared.liquid`:
  - Add function in the appropriate section (Helper Functions, Text Processing, etc.)
  - Function becomes available to all layouts

## API Reference

**Swiss OpenData Transport API**
- Base URL: `https://transport.opendata.ch/v1/`
- Endpoint: `connections?from={station}&to={station}&limit={count}` plus `fields[]` filters
- Response structure (fields used by the plugin):
  ```
  {
    connections: [
      {
        from: {
          departure: "2025-11-28T10:30:00+0100",       // scheduled
          platform: "7",                                // scheduled (null at most bus/tram stops)
          prognosis: { departure: "2025-11-28T10:33:00+0100", platform: null },  // expected (may be null)
          station: { name: "Zürich HB" }
        },
        to: {
          arrival: "2025-11-28T10:52:00+0100",          // scheduled
          prognosis: { arrival: null },                    // expected (may be null)
          station: { name: "Winterthur" }
        },
        transfers: 0,
        sections: [
          { journey: { category: "IC", number: "1", name: "000704" } }, // number = line, name = train number
          { journey: { category: "TGV", number: "009218", name: "009218" } }, // no line: number repeats name
          // null journey = walking section
          ...
        ]
      }
    ]
  }
  ```

## Marketplace Listing

- `name` (max 50 chars), `description` (max 35 chars) and `recipe_overview` (min 100 words) are top-level keys in `settings.yml`
- Contact for users: `github_url` in the `author_bio` field (trmnlp's `author_contact_method` check also accepts `email_address` or `learn_more_url`)
- No operator branding: the plugin does not use the SBB name or logo and states it is not affiliated with any operator. The public transport pictograms are not branding: SBB publishes them for any public transport project in Switzerland

## Notes

- No package.json, no build process; deployment uses trmnlp (`gem install trmnl_preview`)
- All code runs in TRMNL's sandboxed environment
- Liquid variables are server-side rendered, JavaScript is client-side
- Pictograms are SVGs embedded in `shared.liquid` and drawn as data URIs; line badges load from `icons.app.sbb.ch` (too many to embed), with the text as a fallback
- All user-facing text is in English; station names stay as the API returns them

## Architecture Changes

**Refactored (Current State):**
- Common code extracted to `shared.liquid` (helper functions, icon mapping, rendering logic, common CSS)
- TRMNL automatically prepends `shared.liquid` to each layout file (no manual include needed)
- Each layout calls `renderDepartures(40, …)`; the Framework's table limit decides how many rows fit
- Eliminates ~200+ lines of duplicate code per file
- Single source of truth for business logic - changes apply to all layouts

**Benefits:**
- Much easier to maintain - fix bugs once instead of in 4 places
- Safer refactoring - no risk of layouts diverging
- Cleaner layout files - focus on structure and styling, not logic
- New layouts can be added easily by including shared code

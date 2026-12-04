# Swiss Transit Connections for TRMNL

A TRMNL e-ink display plugin showing the next live connections for up to three routes you care about on Swiss public transport (trains, trams, buses, ships, cable cars).

## Features

- **Route-based** - configure up to three routes (from → to) and see only the connections that serve them
- **Multiple layout variants** - optimized for full screen, half screen (horizontal/vertical), and quadrant displays
- **One merged list** - connections from all routes are combined and sorted by departure time
- **Delay tracking** - displays real-time delay information
- **Customizable display** - abbreviate station names, hide words
- **Icon-based transport types** - visual indicators for trains, trams, buses, ships, and cable cars

## Installation

### Prerequisites

You need the **TRMNL Developer edition** to use private plugins:
- Upgrade via the device picker dropdown → gear icon → "Developer perks"
- One-time fee of $20 (or included with Developer edition purchase)
- Free for BYOD (Bring Your Own Device) licenses

### Automatic Deployment (this repository)

Pushes to `main` deploy the plugin with [trmnlp](https://github.com/usetrmnl/trmnlp), TRMNL's plugin CLI, via `.github/workflows/trmnl.yml`:

- On pull requests, `trmnlp lint` checks the plugin.
- On `main`, `trmnlp push --force` uploads `src/` to the private plugin whose ID is set in `src/settings.yml` (`id:`).

Setup:
1. Set `id:` in `src/settings.yml` to your private plugin's ID (the number in its settings page URL). Without an ID, `trmnlp push` creates a new plugin on every run.
2. Add your TRMNL API key as a repository secret named `TRMNL_API_KEY` (Settings → Secrets and variables → Actions).

### Deploying from Your Machine

trmnlp needs Ruby 4.0 or newer (or use the `trmnl/trmnlp` Docker image, see its README):

```bash
gem install trmnl_preview
trmnlp login   # stores your API key
trmnlp push    # uploads src/ to the plugin in src/settings.yml
```

### Manual Setup

1. Create a new Private Plugin in TRMNL, or use **"Import new"** on the [Private Plugin settings page](https://usetrmnl.com/plugin_settings?keyname=private_plugin) with a ZIP of the files in `src/`
2. Otherwise copy the contents of `src/settings.yml` to your plugin settings
3. Copy each layout file (`src/full.liquid`, `src/half_horizontal.liquid`, etc.) to the corresponding layout in TRMNL
4. Copy `src/shared.liquid` content (TRMNL will automatically prepend this to each layout)

## Configuration

### Find Your Station IDs

Routes work best with station IDs. Search for a stop and copy its ID on the **[station ID lookup page](https://acoster.github.io/sbb-stationboard/)** (`docs/index.html`, published with GitHub Pages).

The same data is available as JSON from the Swiss OpenData Transport API:

```
https://transport.opendata.ch/v1/locations?query=Basel
```

**Common station IDs:**
- Zürich HB: `8503000`
- Bern: `8507000`
- Basel SBB: `8500010`
- Genève: `8501008`
- Lausanne: `8501120`

Station names also work, but they are matched loosely and are passed into the URL unencoded, so names with spaces or special characters may fail.

### Configuration Options

| Field | Description | Example |
|-------|-------------|---------|
| **Title** | Text shown in the title bar | `Commute` |
| **Route 1 – From / To** | Origin and destination of the first route (required) | `8503000` → `8506000` |
| **Route 2, Route 3** | Optional additional routes | |
| **Direct Only** | Switch: only show connections without changes (filtered on the device, so fewer than 16 rows per route may remain) | on / off |
| **Min Departure Offset** | Hide departures less than N minutes away | `10` |
| **Hide Words** | Remove words from station names | `Zürich, Bahnhof` |
| **Abbreviations** | Shorten station names | `Bahnhof=Bhf.` |

### What a Row Shows

- Pictogram and line of the first vehicle you board (e.g. `S12`, `IR36`, `2`; only the category, such as `TGV`, for trains without a line). Trains get the SBB line badge (the white S16 box, the red IC 1), other lines plain text. The full and half horizontal views show the pictogram
- The route ("Route" column): your destination, prefixed with the origin when routes start at different stations, and with the number of changes if any
- Scheduled departure, delay, platform (inverted when it has changed), and arrival at your destination (the forecast arrival when the API has one)

**Abbreviate station names:**
```
Bahnhof=Bhf., Zürich=ZH, Hauptbahnhof=HB
```

## Data Source

This plugin uses the `connections` endpoint of the [Swiss OpenData Transport API](https://transport.opendata.ch):
- Real-time departure and delay data
- Free, public API
- No authentication required

`settings.yml` lists one polling URL per route. TRMNL fetches each one and exposes the responses as `IDX_0`, `IDX_1`, `IDX_2`. The URLs use `fields[]` filters to keep the payload small.

## Architecture

### Files

- **`src/shared.liquid`** - Common code automatically prepended by TRMNL
  - Reads all plugin settings and polling responses into `CONFIG` and `ROUTE_RESPONSES`
  - Helper functions (data parsing, validation)
  - Icon and category mapping
  - Text processing utilities
  - Main rendering function
  - Common CSS utilities

- **Layout files** (`src/`) - Screen size specific templates. Each fills its view with as many connections as fit (Framework table limit), on both TRMNL OG and X
  - `full.liquid` - Full screen
  - `half_horizontal.liquid` - Half screen horizontal
  - `half_vertical.liquid` - Half screen vertical
  - `quadrant.liquid` - Quarter screen

- **`src/settings.yml`** - Plugin configuration, custom fields and the TRMNL plugin ID

- **`.trmnlp.yml`** - Local preview settings for `trmnlp serve` (sample route values)

- **`.github/workflows/trmnl.yml`** - Lint on pull requests, deploy on `main`

- **`docs/index.html`** - Station ID lookup page, served by GitHub Pages at https://acoster.github.io/sbb-stationboard/ (Settings → Pages → Deploy from branch `main`, folder `/docs`)

### Benefits of Refactored Architecture

- **Single source of truth** - Business logic in one place
- **No code duplication** - ~200 lines of duplicate code eliminated per layout
- **Easy maintenance** - Fix bugs once, applies to all layouts
- **Clean layouts** - Each layout focuses on structure and styling
- **Extensible** - New layouts can easily include shared functionality

## Development

### Making Changes

**For common functionality:**
- Edit `src/shared.liquid`
- Changes automatically apply to all layouts

**For layout-specific changes:**
- Edit the specific layout file
- Adjust column widths or label classes

### Adding Features

1. Add helper functions to `src/shared.liquid`
2. Update `renderDepartures()` if needed
3. Test with all layout variants
4. Update `src/settings.yml` for new configuration options

### Testing

Preview locally with `trmnlp serve` (http://localhost:4567; sample routes in `.trmnlp.yml`), and check `trmnlp lint`. Then deploy to TRMNL and test with different:
- One, two and three routes, including routes from different origins
- Direct-only on and off
- Screen layouts
- Transport type mixes

## Credits

- **Original Author:** David M. ([Instagram](https://www.instagram.com/david_meury/), [GitHub](https://github.com/notaprogrammer-alt))
- **Updated by:** Jens-Christian Fischer - Refactored for polling, code optimization
- **Data Source:** [Swiss OpenData Transport](https://transport.opendata.ch)
- **Pictograms and line badges:** Swiss public transport pictograms and timetable icons from [SBB](https://digital.sbb.ch/en/foundation/assets/pictos/) ([timetable icons](https://digital.sbb.ch/en/foundation/assets/fpl/)), used under their [rights of use](https://digital.sbb.ch/en/foundation/brand/copyrights/) for public transport projects in Switzerland

## Resources

- [TRMNL Private Plugins Documentation](https://help.usetrmnl.com/en/articles/9510536-private-plugins)
- [TRMNL Screen Templating](https://docs.usetrmnl.com/go/private-plugins/templates)
- [Swiss OpenData Transport API Docs](https://transport.opendata.ch/docs.html)
- [Importing/Exporting Plugins](https://help.usetrmnl.com/en/articles/10542599-importing-and-exporting-private-plugins)

## License

This plugin is provided as-is for use with TRMNL devices. Feel free to modify and adapt for your needs.

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Test with multiple layout variants
4. Submit a pull request

---

**Note:** This is a private plugin for TRMNL e-ink displays. You need a TRMNL device and Developer edition to use it.

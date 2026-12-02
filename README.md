# SBB Connections for TRMNL

A TRMNL e-ink display plugin showing the next live connections for up to three routes you care about on Swiss public transport (trains, trams, buses, ships, cable cars).

## Features

- **Route-based** - configure up to three routes (from → to) and see only the connections that serve them
- **Multiple layout variants** - optimized for full screen, half screen (horizontal/vertical), and quadrant displays
- **One merged list** - connections from all routes are combined and sorted by departure time
- **Walking time calculation** - shows when you need to leave to catch your connection
- **Delay tracking** - displays real-time delay information
- **Customizable display** - abbreviate station names, hide words, optional color mode
- **Icon-based transport types** - visual indicators for trains, trams, buses, ships, and cable cars

## Installation

### Prerequisites

You need the **TRMNL Developer edition** to use private plugins:
- Upgrade via the device picker dropdown → gear icon → "Developer perks"
- One-time fee of $20 (or included with Developer edition purchase)
- Free for BYOD (Bring Your Own Device) licenses

### Import the Plugin

1. Download the latest release ZIP file from this repository
2. Go to your [TRMNL Private Plugin settings page](https://usetrmnl.com/plugin_settings?keyname=private_plugin)
3. Click **"Import new"** and select the ZIP file
4. The plugin will be automatically added to your playlist

### Alternative: Manual Setup

If you prefer to set it up manually:

1. Create a new Private Plugin in TRMNL
2. Copy the contents of `settings.yml` to your plugin settings
3. Copy each layout file (`full.liquid`, `half_horizontal.liquid`, etc.) to the corresponding layout in TRMNL
4. Copy `shared.liquid` content (TRMNL will automatically prepend this to each layout)

## Configuration

### Find Your Station IDs

Routes work best with station IDs, which can be looked up via the Swiss OpenData Transport API:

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
| **Route N – Walking time** | Minutes to walk to that route's departure stop | `5` |
| **Route 2, Route 3** | Optional additional routes | |
| **Direct Only** | Only show connections without changes (filtered on the device, so fewer than 12 rows per route may remain) | `Yes` or `No` |
| **Min Departure Offset** | Hide departures less than N minutes away | `10` |
| **Hide Words** | Remove words from station names | `Zürich, Bahnhof` |
| **Abbreviations** | Shorten station names | `Bahnhof=Bhf.` |
| **Cableway Icon** | Preferred icon for cable cars | `Gondola` or `Funicular` |
| **Color** | Red SBB logo and blue transport icons (for color displays) | `Yes` or `No` |

### What a Row Shows

- Transport icon and line of the first vehicle you board (e.g. `S12`, `IR36`, `2`)
- The route ("Route" column): your destination, prefixed with the origin when routes start at different stations, and with the number of changes if any
- Scheduled departure, delay, arrival at your destination (the forecast arrival when the API has one), and the time you need to leave ("Leave at" = expected departure minus that route's walking time)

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

- **`shared.liquid`** - Common code automatically prepended by TRMNL
  - Reads all plugin settings and polling responses into `CONFIG` and `ROUTE_RESPONSES`
  - Helper functions (data parsing, validation)
  - Icon and category mapping
  - Text processing utilities
  - Main rendering function
  - Common CSS utilities

- **Layout files** - Screen size specific templates
  - `full.liquid` - Full screen (12 connections, big labels)
  - `half_horizontal.liquid` - Half screen horizontal (5 connections)
  - `half_vertical.liquid` - Half screen vertical (12 connections)
  - `quadrant.liquid` - Quarter screen (5 connections)

- **`settings.yml`** - Plugin configuration and custom fields

### Benefits of Refactored Architecture

- **Single source of truth** - Business logic in one place
- **No code duplication** - ~200 lines of duplicate code eliminated per layout
- **Easy maintenance** - Fix bugs once, applies to all layouts
- **Clean layouts** - Each layout focuses on structure and styling
- **Extensible** - New layouts can easily include shared functionality

## Development

### Making Changes

**For common functionality:**
- Edit `shared.liquid`
- Changes automatically apply to all layouts

**For layout-specific changes:**
- Edit the specific layout file
- Adjust column widths, maxRows, or labelSize

### Adding Features

1. Add helper functions to `shared.liquid`
2. Update `renderDepartures()` if needed
3. Test with all layout variants
4. Update `settings.yml` for new configuration options

### Testing

Deploy to TRMNL and test with different:
- One, two and three routes, including routes from different origins
- Direct-only on and off
- Screen layouts
- Transport type mixes

## Credits

- **Original Author:** David M. ([Instagram](https://www.instagram.com/david_meury/), [GitHub](https://github.com/notaprogrammer-alt))
- **Updated by:** Jens-Christian Fischer - Refactored for polling, code optimization
- **Data Source:** [Swiss OpenData Transport](https://transport.opendata.ch)
- **Icons:** [Icons8](https://icons8.com)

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

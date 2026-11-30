# Bradipo website designs

This directory contains 20 candidate single-page websites for [issue #86](https://github.com/marcoieni/bradipo/issues/86). Each includes a feature tour, a comparison with Stretchly and BreakTimer, an author portrait, and installation instructions.

## Browse the gallery

For a ready-built copy, download [the gallery ZIP](review/gallery.zip), extract it, and open the index in a browser.

To rebuild it, run from the repository root with Python 3.8 or newer.

```sh
python3 website/build.py
open website/dist/index.html
```

Open a card to explore a design. The selector switches between sites. **Open site** opens the standalone page in a new tab for side-by-side comparison. Stars on the index save a shortlist in your browser when local storage is available.

## Export a favorite

For example, to export Menu Bar, run:

```sh
python3 website/build.py --design 11-menu-bar
```

The result is in `website/standalone/11-menu-bar/`. Serve that directory from any static web host, or open its `index.html` locally. Its assets, fonts, and styles travel with it. For another design, use its directory name from `website/concepts/`. Use `--output` to choose another output directory.

## Edit a page

Each concept contains its hero markup, styling, gallery description, and any concept-specific artwork or interactions. The templates in `website/templates/` supply the features, comparison, installation instructions, and author section. The comparison links to the specific releases and describes the measurement method. Update shared product facts there and rebuild.

The mascot and menu-bar mark come from the app’s `Resources/` directory. The author portrait comes from [Marco’s GitHub profile](https://github.com/marcoieni). Sunday Journal credits the [Art Institute of Chicago’s public-domain Seurat painting](https://api.artic.edu/api/v1/artworks/27992). Other pictorial hero artwork was generated for these concepts. Font licenses are included beside their corresponding files.

Gallery thumbnails are browser screenshots at 1280 × 800, reduced to 640 × 400 WebP. The review images show the README before the website work and all 20 proposed homepages.

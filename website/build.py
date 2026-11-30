#!/usr/bin/env python3
"""Build the design gallery or export one standalone Bradipo website."""
import argparse
from html import escape
import json
from pathlib import Path
import shutil
from string import Template

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parent
SECTIONS = ("features", "compare", "author", "install")
META = '<meta name="viewport" content="width=device-width, initial-scale=1">'


def save(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")


def shared_assets(target):
    shutil.copytree(ROOT / "assets", target, dirs_exist_ok=True)
    for source, name in (("Sloth.svg", "sloth.svg"), ("MenuBarSloth.svg", "menu-sloth.svg")):
        shutil.copyfile(REPO / "Resources" / source, target / name)


def make_page(concept, info, target, shared):
    target.mkdir(parents=True, exist_ok=True)
    assets = concept / "assets"
    if assets.is_dir():
        shutil.copytree(assets, target / "assets", dirs_exist_ok=True)
    css = (concept / "style.css").read_text().replace("../../assets/", shared)
    save(target / "style.css", css)
    scripts = f'<script defer src="{shared}install.js"></script>'
    if (concept / "demo.js").is_file():
        shutil.copyfile(concept / "demo.js", target / "demo.js")
        scripts += '\n<script defer src="demo.js"></script>'

    order = info.get("sections", SECTIONS)
    if sorted(order) != sorted(SECTIONS):
        raise ValueError(f"{concept.name} must include all four page sections")
    hero = (concept / "hero.html").read_text()
    sections = "\n".join((ROOT / "templates" / f"{section}.html").read_text() for section in order)
    footer = (ROOT / "templates/footer.html").read_text()
    body = (hero + '\n<main id="details">\n' + sections + '\n</main>\n' + footer).replace("../../assets/", shared)
    save(target / "index.html", f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">{META}
<title>Bradipo · A break reminder for your Mac</title>
<meta name="description" content="Bradipo is a free, open-source macOS menu-bar app that reminds you to take breaks. Explore its features, compare alternatives and install it.">
<link rel="icon" href="{shared}sloth.svg" type="image/svg+xml">
<link rel="stylesheet" href="{shared}fonts/fonts.css">
<link rel="stylesheet" href="{shared}base.css">
<link rel="stylesheet" href="style.css">
{scripts}
</head>
<body><a class="skip-link" href="#details">Skip to product details</a>
{body}
</body>
</html>
''')


def make_gallery(concepts, target):
    folder = ROOT / "gallery"
    shutil.copytree(folder / "thumbs", target / "thumbs", dirs_exist_ok=True)
    for filename in ("gallery.css", "gallery.js", "review.js"):
        shutil.copyfile(folder / filename, target / filename)
    cards = []
    options = []
    for concept, info in concepts:
        slug = escape(concept.name)
        number = slug.split("-")[0]
        name = escape(info["name"])
        description = escape(info["description"])
        cards.append(f'''<article class="design-card" data-design="{slug}">
  <a class="card-link" href="designs/{slug}/index.html" data-review="review.html#{slug}">
    <img src="thumbs/{slug}.webp" width="640" height="400" loading="lazy" decoding="async" alt="">
    <div class="card-title"><span>{number}</span><h2>{name}</h2></div>
    <p>{description}</p>
  </a>
  <button class="save" type="button" aria-label="Shortlist {name}" aria-pressed="false" hidden>☆</button>
</article>''')
        options.append(f'<option value="{slug}">{number} · {name}</option>')
    for filename, values in (("index.html", {"cards": "\n".join(cards), "total": len(cards)}),
                             ("review.html", {"options": "\n".join(options)})):
        save(target / filename, Template((folder / filename).read_text()).substitute(values))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--design", metavar="SLUG", help="Export one design, without the gallery.")
    parser.add_argument("--output", type=Path, help="Override the output directory.")
    args = parser.parse_args()
    concepts_dir = ROOT / "concepts"
    if args.design:
        choices = {p.name: p for p in concepts_dir.iterdir() if p.is_dir()}
        if args.design not in choices:
            parser.error("Choose a design from " + ", ".join(sorted(choices)))
        concept = choices[args.design]
        target = args.output or ROOT / "standalone" / concept.name
        shared_assets(target / "shared")
        make_page(concept, json.loads((concept / "meta.json").read_text()), target, "shared/")
    else:
        target = args.output or ROOT / "dist"
        shared_assets(target / "assets")
        concepts = [(p, json.loads((p / "meta.json").read_text()))
                    for p in sorted(concepts_dir.iterdir()) if p.is_dir()]
        for concept, info in concepts:
            make_page(concept, info, target / "designs" / concept.name, "../../assets/")
        make_gallery(concepts, target)
    print((target / "index.html").resolve())


if __name__ == "__main__":
    main()

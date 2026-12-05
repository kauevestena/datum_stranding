"""Build the static HTML wiki from the repository's specifications."""

import argparse
import hashlib
import json
from html import escape
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
SPEC_ROOT = ROOT / "specs" / "wiki"
OUT = ROOT / "docs"
REVIEW = SPEC_ROOT / "reviewed-sources.json"
REFERENCED_SPECS = (
    "specs/world-and-story.md",
    "specs/field-mission.md",
    "specs/controls-and-hud.md",
    "specs/localization.md",
    "specs/encounter-tuning.md",
    "specs/difficulty.md",
    "specs/world-layout.md",
    "specs/survey-model.md",
    "specs/openmw.md",
    "specs/roadmap.md",
    "tools/omw_probe.sh",
    ".github/workflows/engine-probe.yml",
)


REPO_URL = "https://github.com/kauevestena/datum_stranding"


def render_page(slug, page, catalog, canon):
    title = page["title"]
    category = page["category"]
    intro = page["intro"]
    parts = page["sections"]
    facts = page["facts"]
    sources = page["sources"]
    related = page["related"]
    title = 'Datum Stranding' if slug == 'index' else title
    menu = ''.join(
        f'<li><a href="{key}.html"' + (' aria-current="page"' if key == slug else '') +
        f'>{escape(catalog[key]["title"])}</a></li>'
        for key in ('index', 'articles', 'history', 'canon', 'monsters', 'install')
    )
    toc = ''.join(f'<li><a href="#{key}">{label}</a></li>' for key, label, _ in parts)
    body = '\n'.join(f'<section aria-labelledby="{key}"><h2 id="{key}">{label}</h2>\n{section_html(html, canon, catalog)}\n</section>'
                     for key, label, html in parts)
    facts_html = ''.join(f'<div><dt>{label}</dt><dd>{value}</dd></div>' for label, value in facts)
    infobox = f'<aside class="infobox" aria-label="Article facts"><h2>At a glance</h2><dl>{facts_html}</dl></aside>' if facts else ''
    warning = '<p class="spoiler"><strong>Campaign spoilers.</strong> This article covers events and revelations from the full story.</p>' if page["spoiler"] else ''
    related_html = ('<section aria-labelledby="related"><h2 id="related">See also</h2><ul class="related">' +
                    ''.join(f'<li><a href="{key}.html">{escape(catalog[key]["title"])}</a></li>' for key in related) + '</ul></section>') if related else ''
    sources_html = ('<section aria-labelledby="references"><h2 id="references">References</h2><ul>' +
                    ''.join(f'<li><a href="{escape(url, quote=True)}">{label}</a></li>' for label, url in sources) +
                    '</ul></section>') if sources else ''
    return f'''<!doctype html>
<!-- Generated from specs by tools/build_wiki.py. -->
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>{escape(title)} | Datum Stranding Wiki</title>
  <link rel="stylesheet" href="wiki.css">
</head>
<body>
  <a class="skip-link" href="#main">Skip to content</a>
  <header class="masthead">
    <div class="masthead-inner">
      <a class="brand" href="index.html"><span class="brand-mark" aria-hidden="true">DS</span><span>Datum Stranding <small>Game wiki</small></span></a>
      <nav class="primary" aria-label="Wiki"><ul>{menu}</ul></nav>
    </div>
  </header>
  <div class="layout">
    <nav class="contents" aria-label="On this page"><h2>Contents</h2><ol>{toc}</ol></nav>
    <main id="main">
      <article>
        <header class="article-head"><p class="category">{escape(category)}</p><h1>{escape(title)}</h1></header>
        {warning}
        <div class="lead">{infobox}{intro}</div>
        {body}
        {related_html}
        {sources_html}
      </article>
    </main>
  </div>
  <footer class="footer"><a href="index.html">Datum Stranding Wiki</a><a href="{REPO_URL}">Project repository</a></footer>
</body>
</html>
'''

def render_directory(catalog):
    groups = {}
    for slug, article in catalog.items():
        if slug in ("index", "articles"):
            continue
        groups.setdefault(article["category"], []).append((slug, article))

    parts = []
    for category, articles in sorted(groups.items()):
        parts.append(f"<h3>{escape(category)}</h3><ul>")
        for slug, article in sorted(articles, key=lambda item: item[1]["title"].casefold()):
            title = escape(article["title"])
            spoiler = " (campaign spoilers)" if article["spoiler"] else ""
            parts.append(f'<li><a href="{slug}.html">{title}</a>{spoiler}</li>')
        parts.append("</ul>")
    return "\n".join(parts)


def section_html(section, canon, catalog):
    if isinstance(section, str):
        return section
    if section.get("directory"):
        return render_directory(catalog)
    paragraphs = []
    for label in section["canon"]:
        text = escape(canon[label])
        text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
        text = re.sub(r"\*([^*]+)\*", r"<em>\1</em>", text)
        paragraphs.append(f"<p>{text}</p>")
    return "\n".join(paragraphs)



def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def read_story_canon():
    story = (ROOT / "specs/world-and-story.md").read_text(encoding="utf-8")
    _, _, canon = story.partition("## Canon (writers only)\n")
    if not canon:
        raise ValueError("Missing writers-only canon in specs/world-and-story.md")
    _, origin, *_ = canon.strip().split("\n\n", maxsplit=2)
    paragraphs = {"origin": origin}
    for block in story.split("\n\n"):
        label = re.match(r"^\*\*(.+?)\.\*\*\s+(.+)$", block, flags=re.DOTALL)
        if label:
            name, text = label.groups()
            paragraphs[name] = text
    return paragraphs


def source_digests():
    return {
        name: hashlib.sha256((ROOT / name).read_text(encoding="utf-8").encode("utf-8")).hexdigest()
        for name in REFERENCED_SPECS
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="check the committed HTML and source review")
    mode.add_argument("--reviewed", action="store_true", help="record that the wiki articles were checked against changed specs, then rebuild")
    args = parser.parse_args()

    current = source_digests()
    approved = read_json(REVIEW) if REVIEW.is_file() else {}
    if current != approved and not args.reviewed:
        changed = sorted(name for name in current.keys() | approved.keys()
                         if current.get(name) != approved.get(name))
        print("Review the wiki articles against these updated specifications:", file=sys.stderr)
        for name in changed:
            print(f"  {name}", file=sys.stderr)
        print("Update specs/wiki as needed, then run python3 tools/build_wiki.py --reviewed.",
              file=sys.stderr)
        return 1

    catalog = read_json(SPEC_ROOT / "articles.json")
    catalog["install"] = read_json(SPEC_ROOT / "installation.json")
    canon = read_story_canon()
    rendered = {
        OUT / f"{slug}.html": render_page(slug, page, catalog, canon)
        for slug, page in catalog.items()
    }

    if args.check:
        stale = sorted(path for path, html in rendered.items()
                       if not path.is_file() or path.read_bytes() != html.encode("utf-8"))
        stale.extend(sorted(set(OUT.glob("*.html")) - rendered.keys()))
        if stale:
            print("Wiki HTML differs from the specifications. Run python3 tools/build_wiki.py.",
                  file=sys.stderr)
            for path in stale:
                print(f"  {path.relative_to(ROOT)}", file=sys.stderr)
            return 1
        print(f"Verified {len(rendered)} generated wiki pages.")
        return 0

    OUT.mkdir(exist_ok=True)
    for path, html in rendered.items():
        path.write_bytes(html.encode("utf-8"))
    if args.reviewed:
        REVIEW.write_text(json.dumps(current, indent=2, sort_keys=True) + "\n",
                          encoding="utf-8", newline="\n")
    print(f"Generated {len(rendered)} wiki pages.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

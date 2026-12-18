#!/usr/bin/env python3
"""The title screen, the menu buttons and the credits roll, in English and
Brazilian Portuguese (M6.2).

The engine draws its main and pause menus from fixed texture names
(textures/menu_morrowind.dds for the title, textures/menu_<button>[_over,
_pressed].dds for each button) and plays video/mw_credits.bik for Credits. It
has no localized variant of either, so each language gets its own data
directory, content/menu/<locale>/, which play.sh (and the probe) adds last for
the language the settings name.

    python3 tools/gen_menu.py           # needs Pillow and ffmpeg; writes content/menu/
    python3 tools/gen_menu.py --roll    # only the roll's Lua data (no Pillow, no ffmpeg)
    python3 tools/gen_menu.py --roll --check   # fails if that data is not up to date
    python3 tools/gen_menu.py --end-title      # only the end's title screens (Pillow)

The game's own end (C5.8c, specs/divide.md#the-end) rolls the same credits in
Lua, as the engine's video cannot be played from a script: each language's
directory also gets scripts/datum/credits_roll.lua, the lines of ROLL as data,
and textures/datum/title_end.dds, the title drawn clear of the in-game menu.

The title is composed at 4:3, the shape the engine shows it in, and stored at
2048 x 1024. Textures are DXT1 (the title) and DXT5 (the buttons) DDS, as
the template's. The credits roll is a VP8
stream in WebM: the engine's FFmpeg reads it under the .bik name.
"""
import io
import math
import os
import random
import struct
import subprocess
import sys
import tempfile

try:
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
except ImportError:   # --roll needs no image library
    Image = ImageDraw = ImageFilter = ImageFont = None

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT = os.path.join(ROOT, "content", "fonts", "AtkinsonHyperlegible-Regular.otf")
OUT = os.path.join(ROOT, "content", "menu")
SEED = 6200

LOCALES = {
    "en": {
        "kicker": "DS",
        "title": "Twilight of Surveying",
        "tag": "Relay Valley",
        "buttons": {"newgame": "New game", "loadgame": "Load", "savegame": "Save", "options": "Options",
                    "credits": "Credits", "exitgame": "Exit", "return": "Return"},
    },
    "pt_BR": {
        "kicker": "DS",
        "title": "Crepúsculo da Agrimensura",
        "tag": "Vale da Repetidora",
        "buttons": {"newgame": "Novo jogo", "loadgame": "Carregar", "savegame": "Salvar", "options": "Opções",
                    "credits": "Créditos", "exitgame": "Sair", "return": "Voltar"},
    },
}

INK = (232, 228, 214)
AMBER = (240, 178, 74)


def dds(img, alpha=True):
    """Block-compressed DDS as the template's own (DXT5, or DXT1 with no
    alpha), no mipmaps."""
    buf = io.BytesIO()
    img.convert("RGBA" if alpha else "RGB").save(buf, format="DDS", pixel_format="DXT5" if alpha else "DXT1")
    return buf.getvalue()


def font(size):
    return ImageFont.truetype(FONT, size)


def ridge(rng, width, base, amp, rough, step=8):
    """A mountain or treeline profile: heights at every `step` pixels."""
    pts, y = [], base
    for x in range(0, width + step, step):
        y += rng.uniform(-rough, rough)
        y = min(max(y, base - amp), base + amp)
        pts.append((x, y))
    return pts


def pine(draw, x, ground, h, color):
    w = h * 0.36
    tiers = 5
    for i in range(tiers):
        top = ground - h + i * h * 0.16
        half = w * (0.35 + 0.65 * (i + 1) / tiers) / 2
        draw.polygon([(x, top), (x - half, top + h * 0.3), (x + half, top + h * 0.3)], fill=color)
    draw.rectangle([x - h * 0.02, ground - h * 0.12, x + h * 0.02, ground], fill=color)


def title_art(loc, end=False):
    """The title screen at 4:3. With end, the game's end's own (C5.8c): in
    the game the engine centres its menu's six buttons on the screen, so the
    title is drawn smaller in the top band, clear of them, without the tag."""
    W, H = 1440, 1080
    rng = random.Random(SEED)
    img = Image.new("RGB", (W, H))
    px = img.load()
    # The sky: deep blue-grey overhead to a low amber band over the ridge.
    for y in range(H):
        t = y / H
        if t < 0.62:
            k = t / 0.62
            c = [int(a + (b - a) * k ** 1.6) for a, b in zip((10, 14, 22), (58, 52, 50))]
        else:
            k = min(1.0, (t - 0.62) / 0.1)
            c = [int(a + (b - a) * math.sin(k * math.pi / 2)) for a, b in zip((58, 52, 50), (120, 84, 50))]
        for x in range(W):
            px[x, y] = tuple(c)
    draw = ImageDraw.Draw(img, "RGBA")
    # The constellation: one satellite pass arcing over the valley, and
    # scattered dim stars.
    for _ in range(140):
        x, y = rng.uniform(0, W), rng.uniform(0, H * 0.5)
        r = rng.choice((1, 1, 1, 2))
        draw.ellipse([x - r, y - r, x + r, y + r], fill=(200, 210, 230, rng.randint(40, 120)))
    cx, cy, R = W / 2, H * 1.05, H * 0.86
    for i in range(7):
        a = math.radians(205 + i * 21.5)
        x, y = cx + R * math.cos(a), cy + R * math.sin(a)
        draw.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(*AMBER, 150))
    arc = [(cx + R * math.cos(math.radians(a / 2)), cy + R * math.sin(math.radians(a / 2))) for a in range(400, 671)]
    draw.line(arc, fill=(*AMBER, 40), width=2)
    # Far ridges in the haze, then the treeline.
    for base, amp, rough, col in ((700, 70, 9, (52, 50, 54)), (760, 60, 11, (36, 38, 42))):
        pts = ridge(rng, W, base, amp, rough)
        draw.polygon(pts + [(W, H), (0, H)], fill=col)
    fog = Image.new("RGBA", (W, H))
    fd = ImageDraw.Draw(fog)
    for y in range(740, 900):
        fd.line([(0, y), (W, y)], fill=(150, 140, 130, int(70 * math.sin((y - 740) / 160 * math.pi))))
    img = Image.alpha_composite(img.convert("RGBA"), fog.filter(ImageFilter.GaussianBlur(12)))
    draw = ImageDraw.Draw(img, "RGBA")
    x = -20
    while x < W + 40:
        h = rng.uniform(150, 290)
        pine(draw, x, rng.uniform(880, 905), h, (14, 17, 18, 255))
        x += rng.uniform(22, 58)
    draw.rectangle([0, 895, W, H], fill=(10, 12, 13, 255))
    # The title.
    top, ksize, gap, rule, tsize, tgap = (40, 120, 26, 220, 54, 22) if end else (140, 210, 46, 330, 74, 34)
    k = font(ksize)
    kb = draw.textbbox((0, 0), loc["kicker"], font=k)
    draw.text(((W - (kb[2] - kb[0])) / 2 - kb[0], top - kb[1]), loc["kicker"], font=k, fill=(*INK, 255))
    y = top + (kb[3] - kb[1]) + gap
    draw.line([(W / 2 - rule, y), (W / 2 + rule, y)], fill=(*AMBER, 200), width=3)
    t = font(tsize)
    tb = draw.textbbox((0, 0), loc["title"], font=t)
    draw.text(((W - (tb[2] - tb[0])) / 2 - tb[0], y + tgap - tb[1]), loc["title"], font=t, fill=(*INK, 255))
    if end:
        return img.resize((2048, 1024), Image.LANCZOS)
    s = font(36)
    sb = draw.textbbox((0, 0), loc["tag"], font=s)
    draw.text(((W - (sb[2] - sb[0])) / 2 - sb[0], y + 34 + (tb[3] - tb[1]) + 30 - sb[1]), loc["tag"],
              font=s, fill=(*AMBER, 230))
    return img.resize((2048, 1024), Image.LANCZOS)


def button(label, state):
    W, H = 512, 128
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    f = font(54)
    d = ImageDraw.Draw(img)
    b = d.textbbox((0, 0), label, font=f)
    tw, th = b[2] - b[0], b[3] - b[1]
    x, y = (W - tw) / 2 - b[0], (H - th) / 2 - b[1] - 4
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).text((x, y + 2), label, font=f, fill=(0, 0, 0, 230), stroke_width=4, stroke_fill=(0, 0, 0, 230))
    img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(3)))
    d = ImageDraw.Draw(img)
    color = {"": INK, "_over": AMBER, "_pressed": (200, 140, 50)}[state]
    d.text((x, y), label, font=f, fill=(*color, 255))
    if state:
        gap = 22
        for x0, x1 in ((24, x + b[0] - gap), (x + b[0] + tw + gap, W - 24)):
            if x1 - x0 > 8:
                d.line([(x0, H / 2), (x1, H / 2)], fill=(*color, 200), width=3)
    return img


def credits_roll(locale, lines, path):
    """A slow roll of CREDITS text, 1280 x 720, 15 fps, VP8 in WebM."""
    W, H, LINE = 1280, 720, 40
    f, fb = font(28), font(34)
    page = Image.new("RGB", (W, H + LINE * (len(lines) + 4) + H), (10, 12, 14))
    d = ImageDraw.Draw(page)
    y = H
    for text, heading in lines:
        ff = fb if heading else f
        bb = d.textbbox((0, 0), text, font=ff)
        d.text(((W - (bb[2] - bb[0])) / 2 - bb[0], y), text, font=ff, fill=AMBER if heading else INK)
        y += LINE + (14 if heading else 0)
    with tempfile.TemporaryDirectory() as tmp:
        src = os.path.join(tmp, "roll.png")
        page.save(src)
        speed = 60  # pixels per second
        dur = (page.height - H) / speed
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-loop", "1", "-framerate", "15", "-i", src,
                        "-vf", f"crop={W}:{H}:0:'min(t*{speed},ih-{H})'", "-t", f"{dur:.2f}",
                        "-c:v", "libvpx", "-b:v", "250k", "-pix_fmt", "yuv420p", "-flags", "+bitexact",
                        "-fflags", "+bitexact", "-f", "webm", path], check=True)


ROLL = {
    "en": [("DS: Twilight of Surveying", True), ("Relay Valley", False), ("", False),
           ("The game", True), ("Datum Stranding contributors", False),
           ("Code under the MIT license; art, sound and text under CC BY 4.0", False), ("", False),
           ("Type", True), ("Atkinson Hyperlegible, Braille Institute of America (OFL 1.1)", False), ("", False),
           ("Engine", True), ("OpenMW {engine}, the OpenMW team (GPL-3.0)", False),
           ("github.com/OpenMW/openmw", False), ("", False),
           ("Game template", True), ("OpenMW example-suite (CC0 1.0)", False),
           ("gitlab.com/OpenMW/example-suite", False), ("", False),
           ("Every file, its source and its license:", False), ("CREDITS.txt and LICENSES/ beside play.sh", False),
           ("", False), ("Thank you for playing.", True)],
    "pt_BR": [("DS: Crepúsculo da Agrimensura", True), ("Vale da Repetidora", False), ("", False),
              ("O jogo", True), ("Colaboradores do Datum Stranding", False),
              ("Código sob a licença MIT; arte, som e texto sob CC BY 4.0", False), ("", False),
              ("Tipografia", True), ("Atkinson Hyperlegible, Braille Institute of America (OFL 1.1)", False),
              ("", False),
              ("Motor", True), ("OpenMW {engine}, equipe do OpenMW (GPL-3.0)", False),
              ("github.com/OpenMW/openmw", False), ("", False),
              ("Modelo de jogo", True), ("OpenMW example-suite (CC0 1.0)", False),
              ("gitlab.com/OpenMW/example-suite", False), ("", False),
              ("Cada arquivo, sua origem e sua licença:", False), ("CREDITS.txt e LICENSES/ ao lado de play.sh", False),
              ("", False), ("Obrigado por jogar.", True)],
}
ENGINE = "0.51.0"


def credit_lines(locale):
    return [(text.format(engine=ENGINE), heading) for text, heading in ROLL[locale]]


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def roll_lua(locale):
    """The roll's lines as a Lua module, for scripts/datum/ending.lua."""
    out = ["-- Generated by tools/gen_menu.py from its ROLL: do not edit. The credits",
           f"-- roll's lines in {locale}, each with whether it is a heading (C5.8c).", "return {"]
    for text, heading in credit_lines(locale):
        out.append(f"  {{ text = {lua_string(text)}, heading = {'true' if heading else 'false'} }},")
    out.append("}")
    return "\n".join(out) + "\n"


def roll_path(locale):
    return os.path.join(OUT, locale, "scripts", "datum", "credits_roll.lua")


def write_rolls(check=False):
    stale = []
    for locale in LOCALES:
        path, want = roll_path(locale), roll_lua(locale)
        if check:
            try:
                with open(path, encoding="utf-8") as f:
                    if f.read() == want:
                        continue
            except FileNotFoundError:
                pass
            stale.append(os.path.relpath(path, ROOT))
            continue
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(want)
    if check:
        if stale:
            print("gen_menu: out of date (run python3 tools/gen_menu.py --roll): " + ", ".join(stale))
            return 1
        print(f"gen_menu: the roll's Lua data is up to date in {len(LOCALES)} languages")
    return 0


def end_title_path(locale):
    return os.path.join(OUT, locale, "textures", "datum", "title_end.dds")


def write_end_titles():
    for locale, loc in LOCALES.items():
        path = end_title_path(locale)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(dds(title_art(loc, end=True), alpha=False))
        print(f"gen_menu: {locale}: the end's title")


def main():
    if "--roll" in sys.argv[1:]:
        return write_rolls(check="--check" in sys.argv[1:])
    if "--end-title" in sys.argv[1:]:
        return write_end_titles()
    write_rolls()
    write_end_titles()
    for locale, loc in LOCALES.items():
        tex = os.path.join(OUT, locale, "textures")
        os.makedirs(tex, exist_ok=True)
        with open(os.path.join(tex, "menu_morrowind.dds"), "wb") as f:
            f.write(dds(title_art(loc), alpha=False))
        for name, label in loc["buttons"].items():
            for state in ("", "_over", "_pressed"):
                with open(os.path.join(tex, f"menu_{name}{state}.dds"), "wb") as f:
                    f.write(dds(button(label, state)))
        vid = os.path.join(OUT, locale, "video")
        os.makedirs(vid, exist_ok=True)
        credits_roll(locale, credit_lines(locale), os.path.join(vid, "mw_credits.bik"))
        print(f"gen_menu: {locale}: title, {len(loc['buttons']) * 3} buttons, credits roll")


if __name__ == "__main__":
    sys.exit(main())

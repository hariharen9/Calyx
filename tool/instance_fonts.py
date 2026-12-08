"""Instantiate static TTFs from the bundled variable fonts.

Usage: python tool/instance_fonts.py

Reads the variable fonts downloaded from google/fonts (see tool/fetch_fonts.ps1)
and writes one static TTF per weight into assets/fonts/, matching the filenames
declared in pubspec.yaml.
"""

import os
import sys

from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

SRC = os.environ.get(
    "CALYX_FONT_SRC",
    os.path.join(os.environ.get("TEMP", "/tmp"), "calyx-fonts"),
)
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "fonts")

# family variable file -> list of (file suffix, weight, axes override)
JOBS = [
    ("Outfit-var.ttf", "Outfit", [("Light", 300), ("Regular", 400), ("Medium", 500), ("SemiBold", 600)]),
    ("Figtree-var.ttf", "Figtree", [("Regular", 400), ("Medium", 500), ("SemiBold", 600), ("Bold", 700)]),
    ("Archivo-var.ttf", "Archivo", [("Regular", 400), ("Medium", 500), ("SemiBold", 600), ("Bold", 700), ("ExtraBold", 800)]),
    ("Fredoka-var.ttf", "Fredoka", [("Regular", 400), ("Medium", 500), ("SemiBold", 600), ("Bold", 700)]),
    ("Nunito-var.ttf", "Nunito", [("Medium", 500), ("SemiBold", 600), ("Bold", 700), ("ExtraBold", 800)]),
]


def static_family(src_name, family, entries):
    for suffix, weight in entries:
        font = TTFont(os.path.join(SRC, src_name))
        axes = {"wght": weight}
        if "wdth" in [a.axisTag for a in font["fvar"].axes]:
            axes["wdth"] = 100
        inst = instancer.instantiateVariableFont(font, axes)
        # Make it a real static font: drop the variation tables.
        for tag in ("fvar", "gvar", "avar", "cvar", "MVAR", "STAT", "HVAR"):
            if tag in inst:
                del inst[tag]
        for rec in inst["name"].names:
            if rec.nameID in (1, 2, 4, 6, 16, 17):
                try:
                    value = rec.toUnicode()
                except Exception:
                    continue
                if rec.nameID == 1:
                    value = family
                elif rec.nameID == 2:
                    value = suffix.replace("SemiBold", "SemiBold").replace("ExtraBold", "ExtraBold")
                elif rec.nameID == 4:
                    value = family if suffix == "Regular" else f"{family} {suffix}"
                elif rec.nameID == 6:
                    value = f"{family}-{suffix}"
                elif rec.nameID == 16:
                    value = family
                elif rec.nameID == 17:
                    value = suffix
                rec.string = value.encode(rec.getEncoding()) if rec.getEncoding() else value
        # Fill the OS/2 weight class so engines pick the right face.
        inst["OS/2"].usWeightClass = weight
        target = os.path.join(OUT, f"{family}-{suffix}.ttf")
        inst.save(target)
        print("wrote", target, weight)


def mono_family(src_name, family, entries):
    for suffix, weight in entries:
        font = TTFont(os.path.join(SRC, src_name))
        inst = instancer.instantiateVariableFont(font, {"wght": weight})
        for tag in ("fvar", "gvar", "avar", "cvar", "MVAR", "STAT", "HVAR"):
            if tag in inst:
                del inst[tag]
        for rec in inst["name"].names:
            if rec.nameID in (1, 2, 4, 6, 16, 17):
                try:
                    value = rec.toUnicode()
                except Exception:
                    continue
                if rec.nameID == 1:
                    value = family
                elif rec.nameID == 4:
                    value = family if suffix == "Regular" else f"{family} {suffix}"
                elif rec.nameID == 6:
                    value = f"{family}-{suffix}"
                elif rec.nameID == 16:
                    value = family
                elif rec.nameID == 17:
                    value = suffix
                rec.string = value.encode(rec.getEncoding()) if rec.getEncoding() else value
        inst["OS/2"].usWeightClass = weight
        target = os.path.join(OUT, f"{family}-{suffix}.ttf")
        inst.save(target)
        print("wrote", target, weight)


def main():
    os.makedirs(OUT, exist_ok=True)
    for src, family, entries in JOBS:
        path = os.path.join(SRC, src)
        if not os.path.exists(path):
            print("missing", path, file=sys.stderr)
            return 1
        static_family(src, family, entries)
    # Anton is a single static weight already.
    import shutil

    shutil.copyfile(os.path.join(SRC, "Anton-Regular.ttf"), os.path.join(OUT, "Anton-Regular.ttf"))
    print("wrote", os.path.join(OUT, "Anton-Regular.ttf"))
    if os.path.exists(os.path.join(SRC, "Geist-var.ttf")):
        for src, family, entries in [
            ("Geist-var.ttf", "Geist", [("Regular", 400), ("Medium", 500), ("SemiBold", 600), ("Bold", 700)]),
            ("GeistMono-var.ttf", "GeistMono", [("Regular", 400), ("Medium", 500), ("SemiBold", 600)]),
        ]:
            static_family(src, family, entries)
    else:
        print("note: Geist files missing in", SRC)
    return 0


if __name__ == "__main__":
    sys.exit(main())

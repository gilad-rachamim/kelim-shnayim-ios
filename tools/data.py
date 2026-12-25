"""בונה את קובצי הטקסט והלוח שבאפליקציה. שימוש: python -I -X utf8 tools/data.py <תיקיית-מטמון>
מקורות: Sefaria (מקרא, אונקלוס, חלוקת פרשות), Hebcal (פרשת השבוע בארץ ישראל וחלוקת העליות, גם בפרשות מחוברות)."""
import datetime, json, sys, urllib.parse, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE = Path(sys.argv[1]); CACHE.mkdir(parents=True, exist_ok=True)
BOOKS = [("Genesis", "בראשית"), ("Exodus", "שמות"), ("Leviticus", "ויקרא"), ("Numbers", "במדבר"), ("Deuteronomy", "דברים")]
TORAH_VERSION = "Tanach with Ta'amei Hamikra"
ONKELOS_VERSION = "Targum Onkelos, vocalized according to the Yemenite Taj"
YEARS = range(2025, 2047)


def get(name, url):
    f = CACHE / name
    if not f.exists():
        req = urllib.request.Request(url, headers={"User-Agent": "kelim-data-build"})
        with urllib.request.urlopen(req, timeout=120) as r:
            f.write_bytes(r.read())
    return json.loads(f.read_text(encoding="utf-8"))


def sefaria_text(ref, version, name):
    q = urllib.parse.urlencode({"version": "hebrew|" + version})
    url = f"https://www.sefaria.org/api/v3/texts/{urllib.parse.quote(ref)}?{q}"
    d = get(name, url)
    if not d["versions"]:  # שם הגרסה של אונקלוס בראשית נגמר ברווח
        (CACHE / name).unlink()
        q = urllib.parse.urlencode({"version": "hebrew|" + version + " "})
        d = get(name, f"https://www.sefaria.org/api/v3/texts/{urllib.parse.quote(ref)}?{q}")
    v = d["versions"][0]
    assert v["versionTitle"].strip() == version, v["versionTitle"]
    return v


def span(ref):
    """'Exodus 30:11-31:17' / 'Deuteronomy 31:1-30' -> (ספר, [פרק, פסוק, פרק, פסוק])"""
    book, rng = ref.replace("–", "-").rsplit(" ", 1)
    a, _, b = rng.partition("-")
    b = b or a.split(":")[1]
    c1, v1 = map(int, a.split(":"))
    c2, v2 = map(int, b.split(":")) if ":" in b else (c1, int(b))
    return [n for n, _ in BOOKS].index(book), [c1, v1, c2, v2]


torah, onkelos, singles, licenses = [], [], [], {}
for i, (en, he) in enumerate(BOOKS):
    t = sefaria_text(en, TORAH_VERSION, f"{en}.t.json")
    o = sefaria_text(f"Onkelos {en}", ONKELOS_VERSION, f"{en}.o.json")
    licenses["torah"], licenses["onkelos"] = t["license"], o["license"]
    assert [len(c) for c in t["text"]] == [len(c) for c in o["text"]], en
    assert all(x for c in t["text"] + o["text"] for x in c), en
    torah.append(t["text"]); onkelos.append(o["text"])
    idx = get(f"{en}.i.json", f"https://www.sefaria.org/api/v2/raw/index/{en}")
    for n in idx["alt_structs"]["Parasha"]["nodes"]:
        heb = n.get("heTitle") or next((x["text"] for x in n.get("titles", []) if x["lang"] == "he" and x.get("primary")), "")
        if not heb:
            term = get(f"term-{n['sharedTitle']}.json", "https://www.sefaria.org/api/terms/" + urllib.parse.quote(n["sharedTitle"]))
            heb = next(x["text"] for x in term["titles"] if x["lang"] == "he" and x.get("primary"))
        singles.append({"en": n["sharedTitle"], "name": heb, "book": i, "range": span(n["wholeRef"])[1],
                        "aliyot": [span(r)[1] for r in n["refs"]]})
assert len(singles) == 54
licenses["torahVersion"], licenses["onkelosVersion"] = TORAH_VERSION, ONKELOS_VERSION


def slug(en):
    return "".join(ch for ch in en.lower().replace(" ", "-") if ch.isalnum() or ch == "-")


found, weeks, variants = {}, [], {}
for year in YEARS:
    d = get(f"hebcal-{year}.json", f"https://www.hebcal.com/hebcal?v=1&cfg=json&s=on&i=on&leyning=on&year={year}")
    for it in d["items"]:
        if it["category"] != "parashat":
            continue
        ly = it["leyning"]
        whole = span(ly["torah"].split(";")[0].split(",")[0].strip())
        book, start, end = whole[0], tuple(whole[1][:2]), tuple(whole[1][2:])
        # בשבתות מיוחדות Hebcal מחליף עליות בקריאת המוסף; את החלוקה לוקחים רק משבתות רגילות
        al = None
        if not any("|" in ly[str(k)] for k in range(1, 8)):
            parts = [span(ly[str(k)]) for k in range(1, 8)]
            if all(p[0] == book for p in parts) and tuple(parts[0][1][:2]) == start and tuple(parts[-1][1][2:]) == end:
                al = [p[1] for p in parts]
        inside = [s for s in singles if s["book"] == book and start <= tuple(s["range"][:2]) and tuple(s["range"][2:]) <= end]
        assert inside and tuple(inside[0]["range"][:2]) == start and tuple(inside[-1]["range"][2:]) == end, (it["date"], it["title"])
        key = "+".join(slug(s["en"]) for s in inside)
        if al:
            variants.setdefault(key, {}).setdefault(json.dumps(al), []).append(it["date"])
        found[key] = {"name": "־".join(s["name"] for s in inside), "book": book}
        weeks.append((it["date"], key))
    # וזאת הברכה: בארץ ישראל קוראים בשמחת תורה, כ״ב בתשרי
    hy = year + 3761
    g = get(f"st-{year}.json", f"https://www.hebcal.com/converter?cfg=json&h2g=1&hy={hy}&hm=Tishrei&hd=22")
    weeks.append((f"{g['gy']}-{g['gm']:02d}-{g['gd']:02d}", "vzot-haberachah"))

assert set(found) == set(variants), set(found) ^ set(variants)
for key, v in variants.items():
    best = max(v, key=lambda k: len(v[k]))
    found[key]["aliyot"] = json.loads(best)
    if len(v) > 1:
        print("aliyah variants", key, {len(x): x[:3] for x in v.values()})
vz = singles[-1]
found["vzot-haberachah"] = {"name": vz["name"], "book": vz["book"], "aliyot": vz["aliyot"]}
# פרשה יחידה שמחוברת בשנים מסוימות ולא בטווח: מוודאים שכל 54 קיימות
for s in singles:
    assert slug(s["en"]) in found, s["en"]
for s in singles[:-1]:
    a, b = found[slug(s["en"])]["aliyot"], s["aliyot"]
    if a != b:
        print("Hebcal/Sefaria differ", s["en"], [(i + 1, x, y) for i, (x, y) in enumerate(zip(a, b)) if x != y])
    found[slug(s["en"])]["aliyot"] = b  # בפרשה יחידה החלוקה של Sefaria; מ-Hebcal רק פרשות מחוברות

order = {slug(s["en"]): i for i, s in enumerate(singles)}
parashot = [{"id": k, **found[k]} for k in sorted(found, key=lambda k: (order[k.split("+")[0]], "+" in k))]
weeks = sorted(set(weeks))
dest = ROOT / "Sources"
dest.mkdir(exist_ok=True)
for name, obj in (("torah.json", torah), ("onkelos.json", onkelos), ("parashot.json", parashot),
                  ("versions.json", licenses)):
    (dest / name).write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")), encoding="utf-8", newline="\n")
(dest / "weeks.tsv").write_text("".join(f"{d}\t{k}\n" for d, k in weeks), encoding="utf-8", newline="\n")
counts = {slug(s["en"]): sum(1 for c, ch in enumerate(torah[s["book"]], 1) for v in range(1, len(ch) + 1)
                             if tuple(s["range"][:2]) <= (c, v) <= tuple(s["range"][2:])) for s in singles}
print(licenses, len(parashot), "readings,", len(weeks), "weeks,", weeks[0][0], "-", weeks[-1][0], "total verses", sum(counts.values()))
(CACHE / "counts.json").write_text(json.dumps(counts), encoding="utf-8")

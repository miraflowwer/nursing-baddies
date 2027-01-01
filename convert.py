import datetime as d, json, re, sys, zipfile
import xml.etree.ElementTree as ET
# Turns an export of her sheet into work.json: convert.py <sheet.xlsx> work.json. Used again on the day she switches.
N = {"m": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}; T = "{%s}" % N["m"]

def fail(msg):
    print(f"error: {msg}", file=sys.stderr)
    sys.exit(1)

if len(sys.argv) != 3:
    fail("usage: convert.py <sheet.xlsx> <output.json>")

try:
    z = zipfile.ZipFile(sys.argv[1])
except FileNotFoundError:
    fail(f"file not found: {sys.argv[1]}")
except zipfile.BadZipFile:
    fail(f"not a valid .xlsx file: {sys.argv[1]}")

names = set(z.namelist())
if "xl/sharedStrings.xml" not in names:
    fail("missing xl/sharedStrings.xml (not a standard Excel export)")
for term in (1, 2):
    if f"xl/worksheets/sheet{term}.xml" not in names:
        fail(f"missing xl/worksheets/sheet{term}.xml")

try:
    ss = ["".join(t.text or "" for t in si.iter(T + "t")) for si in ET.fromstring(z.read("xl/sharedStrings.xml")).findall("m:si", N)]
except ET.ParseError as e:
    fail(f"could not read xl/sharedStrings.xml: {e}")

out = []
for term in (1, 2):
    try:
        sheet = ET.fromstring(z.read(f"xl/worksheets/sheet{term}.xml"))
    except ET.ParseError as e:
        fail(f"could not read sheet{term}.xml: {e}")
    head = ""; saw_header = False
    for row in sheet.iter(T + "row"):
        c = {}
        for e in row.findall("m:c", N):
            v = e.find("m:v", N)
            if v is not None:
                c[re.sub(r"\d", "", e.get("r"))] = ss[int(v.text)] if e.get("t") == "s" else v.text
        g = lambda k: (c.get(k) or "").strip()
        if g("C") == "CLASS NAME":
            saw_header = True
            for col, want in [("D", "ASSIGNMENT"), ("E", "DESCRIPTION"), ("F", "PRIORITY"), ("G", "STATUS"), ("H", "DATE"), ("I", "TIME"), ("K", "NOTES")]:
                if g(col) and g(col) != want:
                    fail(f"sheet{term} row {row.get('r')}: expected column {col} to be '{want}', found '{g(col)}'")
            continue
        if not saw_header:
            continue
        if not g("C"):
            if any(g(k) for k in "DEFGHK"):
                fail(f"sheet{term} row {row.get('r')}: has content but column C is empty")
            continue
        if not any(g(k) for k in "DEFGHK"):
            head = g("C"); continue
        try:
            due = (d.date(1899, 12, 30) + d.timedelta(float(g("H")))).isoformat()
        except ValueError:
            due = None
        t = g("I")
        if re.fullmatch(r"0?\.\d+", t):
            m = round(float(t) * 1440); t = f"{(m // 60 - 1) % 12 + 1}:{m % 60:02d} {'AM' if m < 720 else 'PM'}"
        part = "" if term == 1 else next((p for p in ("Lab and Lec", "RLE", "LEC", "Lab") if p in g("C")), "")
        title = g("E") or g("D")
        out.append(dict(title=title[:1].upper() + title[1:], subject=g("C") if term == 1 else head, part=part, type=g("D"), priority=g("F") or "Medium",
            status=g("G") or "Not Started", due=due, loose="" if due else ("Around January 2027" if g("H") else ""), time=t, note=g("K"), term=10 + term))
    if not saw_header:
        fail(f"sheet{term}: missing heading row with 'CLASS NAME' in column C")

with open(sys.argv[2], "w", encoding="utf-8") as f:
    json.dump(dict(format=4, items=out), f, indent=1, ensure_ascii=False)

s1 = [o for o in out if o["term"] == 11]; s2 = [o for o in out if o["term"] == 12]
u1 = sum(1 for o in s1 if o["due"] is None); u2 = sum(1 for o in s2 if o["due"] is None)
print(f"{len(out)} items: 1S {len(s1)} ({u1} undated), 2S {len(s2)} ({u2} undated); subjects: {sorted({o['subject'] for o in s2})}")

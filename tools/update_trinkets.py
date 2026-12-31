#!/usr/bin/env python3
"""Rebuilds GearScout/TrinketData.lua from Bloodmallet's public trinket charts (SimulationCraft).

Run from the repo root:  python3 tools/update_trinkets.py
Needs access to bloodmallet.com. Bloodmallet's FAQ: the data is free to use, a shout-out is welcome (README has one).
Each chart value is DPS with that trinket at an item level; "baseline" is the same character with that slot empty.
We keep the gain over baseline in %, at two or three item levels, for one target (raid) and the mean of three and
five targets (dungeons). Nothing is written unless enough charts load and look sane.
"""
import json, re, sys, time, urllib.request, urllib.error, pathlib, datetime

SPECS = {  # Bloodmallet class/spec -> spec ID
    "death_knight/blood": 250, "death_knight/frost": 251, "death_knight/unholy": 252,
    "demon_hunter/havoc": 577, "demon_hunter/vengeance": 581, "demon_hunter/devourer": 1480,
    "druid/balance": 102, "druid/feral": 103, "druid/guardian": 104,
    "evoker/devastation": 1467, "evoker/augmentation": 1473,
    "hunter/beast_mastery": 253, "hunter/marksmanship": 254, "hunter/survival": 255,
    "mage/arcane": 62, "mage/fire": 63, "mage/frost": 64,
    "monk/brewmaster": 268, "monk/windwalker": 269,
    "paladin/protection": 66, "paladin/retribution": 70, "priest/shadow": 258,
    "rogue/assassination": 259, "rogue/outlaw": 260, "rogue/subtlety": 261,
    "shaman/elemental": 262, "shaman/enhancement": 263,
    "warlock/affliction": 265, "warlock/demonology": 266, "warlock/destruction": 267,
    "warrior/arms": 71, "warrior/fury": 72, "warrior/protection": 73,
}
STYLES = {1: "castingpatchwerk", 3: "castingpatchwerk3", 5: "castingpatchwerk5"}
MIN_SPECS, MAX_AGE_DAYS = 24, 60
OUT = pathlib.Path(__file__).resolve().parent.parent / "GearScout" / "TrinketData.lua"


def fetch(spec, style):
    url = f"https://bloodmallet.com/chart/get/trinkets/{style}/{spec}"
    req = urllib.request.Request(url, headers={"User-Agent": "GearScout data builder (github.com/1sixths/gearscout)"})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                d = json.load(r)
            return d if isinstance(d.get("data"), dict) else None
        except (urllib.error.URLError, TimeoutError, ValueError) as e:
            if attempt == 2:
                print(f"  could not read {url}: {e}")
            time.sleep(2)
    return None


def gains(d, spec_id, names):
    """{item_id: {ilvl: % gain}}; versions of one trinket such as [Crit] count as the best one."""
    if d.get("data_type") != "trinkets" or int(d.get("spec_id", 0)) != spec_id:
        raise ValueError(f"unexpected chart: {d.get('title')}")
    base = min(d["data"]["baseline"].values())
    out = {}
    for name, vals in d["data"].items():
        item = d["item_ids"].get(name)
        if name == "baseline" or not item:
            continue
        names[int(item)] = name.split(" [")[0]
        t = out.setdefault(int(item), {})
        for il, dps in vals.items():
            pct = (dps / base - 1) * 100
            if not -3 < pct < 40:
                raise ValueError(f"{name} at {il}: {pct:.1f}% looks wrong")
            t[int(il)] = max(pct, t.get(int(il), -99))
    return out


def thin(t):
    """First, last and (if it bends) middle point."""
    ks = sorted(t)
    if len(ks) <= 2:
        return ks
    a, b = ks[0], ks[-1]
    line = lambda k: t[a] + (t[b] - t[a]) * (k - a) / (b - a)
    mid = max(ks[1:-1], key=lambda k: abs(t[k] - line(k)))
    return [a, mid, b] if abs(t[mid] - line(mid)) > 0.12 else [a, b]


def encode(g):
    return ";".join(f"{i}:" + ",".join(f"{k}={g[i][k]:.2f}" for k in thin(g[i])) for i in sorted(g))


def old_values():
    """{(spec, content, item): {ilvl: gain}} from the file as it is now."""
    out = {}
    if OUT.exists():
        for sid, body in re.findall(r"\n    \[(\d+)\] = \{(.*?)\n    \},", OUT.read_text(encoding="utf-8"), re.S):
            for part, text in re.findall(r'\n      (st|aoe) = "([^"]*)"', body):
                for entry in filter(None, text.split(";")):
                    item, pts = entry.split(":")
                    out[(int(sid), part, int(item))] = {int(k): float(v) for k, v in (p.split("=") for p in pts.split(","))}
    return out


def worth_shipping(old, specs):
    """Reasons to ship: a new or gone chart or trinket, or a gain that moved by 0.5 or more at its first or last item level."""
    new = {}
    for sid, (_, _, st, aoe) in specs.items():
        for part, text in (("st", st), ("aoe", aoe)):
            for entry in filter(None, (text or "").split(";")):
                item, pts = entry.split(":")
                new[(sid, part, int(item))] = {int(k): float(v) for k, v in (p.split("=") for p in pts.split(","))}
    moved = [k for k in new if k in old and any(abs(new[k][i] - old[k][i]) >= 0.5 for i in new[k] if i in old[k])]
    return len(set(new) - set(old)), len(set(old) - set(new)), len(moved)


def main():
    names, specs, dates, missing = {}, {}, [], []
    for spec, sid in SPECS.items():
        charts = {}
        for n, style in STYLES.items():
            charts[n] = fetch(spec, style)
            time.sleep(0.4)
        if not charts[1]:
            missing.append(spec)
            continue
        st = gains(charts[1], sid, names)
        many = [gains(charts[n], sid, names) for n in (3, 5) if charts[n]]
        aoe = {}
        if len(many) == 2:
            for i in many[0]:
                both = {k: (many[0][i][k] + many[1][i][k]) / 2 for k in many[0][i] if k in many[1].get(i, {})}
                if both:
                    aoe[i] = both
        date = charts[1]["timestamp"][:10]
        dates.append(date)
        specs[sid] = (spec, date, encode(st), encode(aoe) if aoe else None)
    if len(specs) < MIN_SPECS:
        sys.exit(f"only {len(specs)} specs had charts; nothing written")
    age = (datetime.date.today() - datetime.date.fromisoformat(max(dates))).days
    if age > MAX_AGE_DAYS:
        sys.exit(f"newest chart is {age} days old; nothing written")
    added, gone, moved = worth_shipping(old_values(), specs)
    print(f"added {added}, gone {gone}, moved by 0.5% or more: {moved}")
    if not (added or gone or moved) and "--force" not in sys.argv:
        print("NO CHANGE worth shipping; file left alone")
        return
    pvp = {re.sub(r"^.*?Gladiator's ", "", n): i for i, n in names.items() if "Gladiator's " in n}
    L = ["local ADDON, ns = ...", "",
         "-- Made by tools/update_trinkets.py from Bloodmallet's trinket charts (https://bloodmallet.com, SimulationCraft).",
         "-- Don't edit by hand. Each entry is itemID:itemLevel=gain,... where gain is % damage over an empty trinket slot.",
         "-- st = one target (raid). aoe = mean of three and five targets (dungeons); missing when Bloodmallet has none.",
         "ns.TrinketData = {", f'  updated = "{max(dates)}",',
         "  -- Gladiator's trinkets by the end of their name, so Aspirant's versions can use the same sims",
         "  pvp = {"]
    L += [f'    ["{k}"] = {v},' for k, v in sorted(pvp.items())]
    L += ["  },", "  specs = {"]
    for sid in sorted(specs):
        spec, date, st, aoe = specs[sid]
        L.append(f'    [{sid}] = {{ date = "{date}", -- {spec}')
        L.append(f'      st = "{st}",')
        if aoe:
            L.append(f'      aoe = "{aoe}",')
        L.append("    },")
    L += ["  },", "}", ""]
    OUT.write_text("\n".join(L), encoding="utf-8", newline="\n")
    print(f"wrote {OUT.name}: {len(specs)} specs, {len(names)} trinkets, newest chart {max(dates)}")
    print("no charts:", ", ".join(missing) or "none")


if __name__ == "__main__":
    main()

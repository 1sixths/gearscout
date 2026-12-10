local ADDON, ns = ...
ns.SpecData = ns.SpecData or {}
-- Midnight Season 2 (patch 12.1.x), researched 2026-12-09.
-- Warrior, Paladin, Hunter, Rogue, Priest. Weights are rating-point values, primary = 1.00.
-- Tier set values are nil: no consulted source stated a percentage.

------------------------------------------------------------------ WARRIOR
ns.SpecData[71] = {
  name = "Arms", class = "WARRIOR", role = "DAMAGER", primary = "str",
  weights = {
    st  = { primary = 1.00, crit = 0.60, haste = 0.52, mastery = 0.45, vers = 0.38 },
    aoe = { primary = 1.00, crit = 0.60, haste = 0.52, mastery = 0.45, vers = 0.38 },
  },
  priority = { st = { "str", "crit", "haste", "mastery", "vers" }, aoe = { "str", "crit", "haste", "mastery", "vers" } },
  talents = { { name = "Colossus (hero tree)", profile = "both", stat = "crit", mult = 1.05, note = "Method: Colossus has extra crit damage, so crit is worth more than for Slayer (magnitude estimated)." } },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "https://method.gg/guides/arms-warrior/stats-races-and-consumables (12.1.7, single order for all content); Icy Veins page was not readable",
}
ns.SpecData[72] = {
  name = "Fury", class = "WARRIOR", role = "DAMAGER", primary = "str",
  weights = {
    st  = { primary = 1.00, mastery = 0.60, haste = 0.52, vers = 0.44, crit = 0.44 },
    aoe = { primary = 1.00, mastery = 0.60, haste = 0.52, vers = 0.44, crit = 0.44 },
  },
  priority = { st = { "str", "mastery", "haste", "vers", "crit" }, aoe = { "str", "mastery", "haste", "vers", "crit" } },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://method.gg/guides/fury-warrior/stats-races-and-consumables (12.1.7: Mastery > Haste > Crit = Vers); https://www.icy-veins.com/wow/fury-warrior-pve-dps-stat-priority (12.1.7: Mastery > Haste > Vers > Crit)",
}
ns.SpecData[73] = {
  name = "Protection", class = "WARRIOR", role = "TANK", primary = "str",
  weights = {
    st  = { primary = 1.00, haste = 0.60, crit = 0.52, vers = 0.50, mastery = 0.40 },
    aoe = { primary = 1.00, haste = 0.60, crit = 0.56, vers = 0.48, mastery = 0.40 },
  },
  priority = { st = { "str", "haste", "crit", "vers", "mastery" }, aoe = { "str", "haste", "crit", "vers", "mastery" } },
  talents = { { name = "Mythic+ parry value", profile = "aoe", stat = "crit", mult = 1.05, note = "Icy Veins: crit increases in value in M+ (parry vs melee hits plus damage); Versatility is better on magic-heavy raid fights." } },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://icy-veins.com/wow/protection-warrior-pve-tank-stat-priority (12.1.7); https://www.method.gg/guides/protection-warrior/stats-races-and-consumables (12.1.7: Haste > Crit = Vers > Mastery)",
}

------------------------------------------------------------------ PALADIN
ns.SpecData[65] = {
  name = "Holy", class = "PALADIN", role = "HEALER", primary = "int",
  weights = {
    st  = { primary = 1.00, mastery = 0.60, haste = 0.52, crit = 0.52, vers = 0.40 },
    aoe = { primary = 1.00, mastery = 0.56, haste = 0.56, crit = 0.50, vers = 0.46 },
  },
  priority = { st = { "int", "mastery", "haste", "crit", "vers" }, aoe = { "int", "mastery", "haste", "crit", "vers" } },
  talents = {
    { name = "Lightsmith: Hammer and Anvil", profile = "both", stat = "crit", mult = 1.10, note = "Crit procs Hammer and Anvil from Judgment crits; Icy Veins ranks crit above haste for Lightsmith (magnitude estimated)." },
    { name = "Herald of the Sun (no Empyrean Legacy)", profile = "both", stat = "crit", mult = 0.92, note = "Crit loses value for Herald of the Sun (magnitude estimated)." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://method.gg/guides/holy-paladin/stats-races-and-consumables (12.1.7: Mastery > Haste = Crit > Vers; in M+ Vers ranks above Mastery); https://www.icy-veins.com/wow/holy-paladin-pve-healing-stat-priority (12.1: Mastery first in M+ too, may shift to Haste/Crit later). The two disagree on M+ Mastery; aoe weights are a compromise.",
}
ns.SpecData[66] = {
  name = "Protection", class = "PALADIN", role = "TANK", primary = "str",
  weights = {
    st  = { primary = 1.00, haste = 0.60, crit = 0.52, vers = 0.45, mastery = 0.38 },
    aoe = { primary = 1.00, haste = 0.60, crit = 0.52, vers = 0.45, mastery = 0.38 },
  },
  priority = { st = { "str", "haste", "crit", "vers", "mastery" }, aoe = { "str", "haste", "crit", "vers", "mastery" } },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "https://method.gg/guides/protection-paladin/stats-races-and-consumables (12.1.7: Item Level > Haste > Crit > Vers > Mastery); Icy Veins page not readable; no raid vs M+ split given",
}
ns.SpecData[70] = {
  name = "Retribution", class = "PALADIN", role = "DAMAGER", primary = "str",
  weights = {
    st  = { primary = 1.00, mastery = 0.60, haste = 0.52, crit = 0.45, vers = 0.38 },
    aoe = { primary = 1.00, mastery = 0.60, haste = 0.52, crit = 0.46, vers = 0.38 },
  },
  priority = { st = { "str", "mastery", "haste", "crit", "vers" }, aoe = { "str", "mastery", "haste", "crit", "vers" } },
  talents = { { name = "Templar: Wrathful Descent / Empyrean Hammer", profile = "aoe", stat = "crit", mult = 1.04, note = "Icy Veins: crit slightly more valuable on AoE for Templar; Method notes Empyrean Hammer crits deal extra AoE damage." } },
  set = { two = nil, four = nil },
  confidence = "high",
  source = "https://www.icy-veins.com/wow/retribution-paladin-pve-dps-stat-priority (12.1.5); https://www.method.gg/guides/retribution-paladin/stats-races-and-consumables (12.1.5); both: Mastery > Haste > Crit > Vers",
}

------------------------------------------------------------------ HUNTER
ns.SpecData[253] = {
  name = "Beast Mastery", class = "HUNTER", role = "DAMAGER", primary = "agi",
  weights = {
    st  = { primary = 1.00, mastery = 0.60, haste = 0.53, crit = 0.52, vers = 0.40 },
    aoe = { primary = 1.00, mastery = 0.60, crit = 0.52, vers = 0.45, haste = 0.38 },
  },
  priority = { st = { "agi", "mastery", "haste", "crit", "vers" }, aoe = { "agi", "mastery", "crit", "vers", "haste" } },
  talents = {
    { name = "Go for the Throat", profile = "both", stat = "crit", mult = 1.04, note = "Method: raises Kill Command crit damage, adding crit value (magnitude estimated)." },
    { name = "Pet damage share in AoE", profile = "aoe", stat = "mastery", mult = 1.05, note = "Method: mastery gains value in AoE because pet damage is a larger share." },
  },
  set = { two = nil, four = nil },
  confidence = "high",
  source = "https://www.method.gg/guides/beast-mastery-hunter/stats-races-and-consumables (12.1.7: ST Mastery > Haste = Crit > Vers; AoE Mastery > Crit > Vers = Haste); https://www.icy-veins.com/wow/beast-mastery-hunter-pve-dps-stat-priority (12.1.7: ST Mastery, Haste, Crit, Vers; M+ Mastery, Crit, Vers, Haste)",
}
ns.SpecData[254] = {
  name = "Marksmanship", class = "HUNTER", role = "DAMAGER", primary = "agi",
  weights = {
    st  = { primary = 1.00, crit = 0.60, mastery = 0.52, vers = 0.45, haste = 0.38 },
    aoe = { primary = 1.00, crit = 0.60, mastery = 0.52, vers = 0.45, haste = 0.38 },
  },
  priority = { st = { "agi", "crit", "mastery", "vers", "haste" }, aoe = { "agi", "crit", "mastery", "vers", "haste" } },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "https://www.method.gg/guides/marksmanship-hunter/stats-races-and-consumables (12.1.5, single order: Agility > Crit > Mastery > Vers > Haste); Icy Veins page not readable",
}
ns.SpecData[255] = {
  name = "Survival", class = "HUNTER", role = "DAMAGER", primary = "agi",
  weights = {
    st  = { primary = 1.00, mastery = 0.60, crit = 0.52, haste = 0.52, vers = 0.40 },
    aoe = { primary = 1.00, mastery = 0.60, haste = 0.52, crit = 0.45, vers = 0.38 },
  },
  priority = { st = { "agi", "mastery", "crit", "haste", "vers" }, aoe = { "agi", "mastery", "haste", "crit", "vers" } },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://method.gg/guides/survival-hunter/stats-races-and-consumables (12.1.7: ST Mastery > Crit = Haste > Vers; AoE Mastery > Haste > Crit > Vers); Icy Veins page not readable",
}

------------------------------------------------------------------ ROGUE
ns.SpecData[259] = {
  name = "Assassination", class = "ROGUE", role = "DAMAGER", primary = "agi",
  weights = {
    st  = { primary = 1.00, crit = 0.60, haste = 0.52, mastery = 0.45, vers = 0.30 },
    aoe = { primary = 1.00, crit = 0.60, haste = 0.52, mastery = 0.45, vers = 0.30 },
  },
  priority = { st = { "agi", "crit", "haste", "mastery", "vers" }, aoe = { "agi", "crit", "haste", "mastery", "vers" } },
  talents = {
    { name = "Seal Fate", profile = "both", stat = "crit", mult = 1.03, note = "Crit generates combo points (magnitude estimated)." },
    { name = "Dashing Scoundrel", profile = "both", stat = "crit", mult = 1.03, note = "Crit linked to energy (magnitude estimated)." },
  },
  set = { two = nil, four = nil },
  confidence = "high",
  source = "https://www.method.gg/guides/assassination-rogue/stats-races-and-consumables (12.1.5: Crit > Haste > Mastery >> Vers); https://www.icy-veins.com/wow/assassination-rogue-pve-dps-stat-priority (12.1.7: same, one list for raid and M+)",
}
ns.SpecData[260] = {
  name = "Outlaw", class = "ROGUE", role = "DAMAGER", primary = "agi",
  weights = {
    st  = { primary = 1.00, haste = 0.60, crit = 0.54, vers = 0.45, mastery = 0.38 },
    aoe = { primary = 1.00, haste = 0.60, crit = 0.54, vers = 0.45, mastery = 0.38 },
  },
  priority = { st = { "agi", "haste", "crit", "vers", "mastery" }, aoe = { "agi", "haste", "crit", "vers", "mastery" } },
  talents = { { name = "Adrenaline Rush / Blade Rush", profile = "both", stat = "haste", mult = 1.05, note = "Haste shortens Adrenaline Rush GCD; Icy Veins targets ~30% haste ST (no Blade Rush) and ~25% AoE/M+, crit up to 40%." } },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.method.gg/guides/outlaw-rogue/stats-races-and-consumables (12.1.5: Haste > Crit > Vers > Mastery); https://icy-veins.com/wow/outlaw-rogue-pve-dps-stat-priority (12.1, Aug 2026: Crit to 40%, Haste to 25-30%, Vers, Mastery)",
}
ns.SpecData[261] = {
  name = "Subtlety", class = "ROGUE", role = "DAMAGER", primary = "agi",
  weights = {
    st  = { primary = 1.00, mastery = 0.60, haste = 0.52, crit = 0.45, vers = 0.38 },
    aoe = { primary = 1.00, mastery = 0.60, haste = 0.52, crit = 0.45, vers = 0.38 },
  },
  priority = { st = { "agi", "mastery", "haste", "crit", "vers" }, aoe = { "agi", "mastery", "haste", "crit", "vers" } },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "https://method.gg/guides/subtlety-rogue/stats-races-and-consumables (stale: patch 12.0.1, updated Mar 2026; Mastery > Haste to ~684 raw > Crit > Vers); Icy Veins page not readable",
}

------------------------------------------------------------------ PRIEST
ns.SpecData[256] = {
  name = "Discipline", class = "PRIEST", role = "HEALER", primary = "int",
  weights = {
    st  = { primary = 1.00, haste = 0.60, mastery = 0.52, crit = 0.45, vers = 0.38 },
    aoe = { primary = 1.00, haste = 0.60, mastery = 0.52, crit = 0.45, vers = 0.38 },
  },
  priority = { st = { "int", "haste", "mastery", "crit", "vers" }, aoe = { "int", "haste", "mastery", "crit", "vers" } },
  talents = { { name = "Voidweaver (Mind Blast reliance)", profile = "both", stat = "haste", mult = 1.05, note = "Method: stack haste to ~1800 rating for Voidweaver; ~1300 is enough for Oracle. Vers is worst but helps survival in high keys." } },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://method.gg/guides/discipline-priest/stats-races-and-consumables (12.1.7: Haste > Mastery > Crit > Vers; no raid/M+ split)",
}
ns.SpecData[257] = {
  name = "Holy", class = "PRIEST", role = "HEALER", primary = "int",
  weights = {
    st  = { primary = 1.00, crit = 0.60, mastery = 0.54, vers = 0.46, haste = 0.40 },
    aoe = { primary = 1.00, haste = 0.60, vers = 0.50, crit = 0.50, mastery = 0.42 },
  },
  priority = { st = { "int", "crit", "mastery", "vers", "haste" }, aoe = { "int", "haste", "vers", "crit", "mastery" } },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "https://www.method.gg/guides/holy-priest/stats-races-and-consumables (12.1.5; raid Crit > Mastery > Vers > Haste; M+ Haste > Vers = Crit > Mastery); Icy Veins page not readable",
}
ns.SpecData[258] = {
  name = "Shadow", class = "PRIEST", role = "DAMAGER", primary = "int",
  -- Voidweaver profile; Archon alternative in talents note.
  weights = {
    st  = { primary = 1.00, mastery = 0.60, haste = 0.52, crit = 0.45, vers = 0.35 },
    aoe = { primary = 1.00, haste = 0.60, mastery = 0.52, crit = 0.45, vers = 0.35 },
  },
  priority = { st = { "int", "mastery", "haste", "crit", "vers" }, aoe = { "int", "haste", "mastery", "crit", "vers" } },
  talents = {
    { name = "Archon (hero tree)", profile = "st", stat = "crit", mult = 1.20, note = "Method: Archon ST order is Mastery > Crit > Haste > Vers (crit above haste); Archon AoE Mastery > Haste > Crit > Vers." },
    { name = "Shadowy Apparitions / Tormented Spirits", profile = "both", stat = "crit", mult = 1.04, note = "Crit-triggered talent value (magnitude estimated)." },
    { name = "Voidform", profile = "aoe", stat = "mastery", mult = 1.05, note = "Mastery applies max effect to all targets in Voidform, raising multi-target value." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.method.gg/guides/shadow-priest/stats-races-and-consumables (12.1.5, per hero tree and ST/AoE; Voidweaver ST Mastery > Haste > Crit > Vers, AoE Haste > Mastery > Crit > Vers); Icy Veins page not readable",
}

local ADDON, ns = ...
ns.SpecData = ns.SpecData or {}

-- GearScout spec stat data, batch 2: DEATHKNIGHT, SHAMAN, MAGE, WARLOCK, MONK.
-- Midnight Season 2 (patch 12.1.x), researched 2026-12-09.
-- Tier set bonuses (Venomous Abyss) are spell-specific buffs; no source states an overall
-- % damage figure, so set = nil/nil throughout. Spell-specific values noted in comments.

-- ===================== DEATH KNIGHT =====================

-- Blood: priority depends on hero talent. Weights = San'layn (Icy Veins lists it first).
-- IV 12.1.7: San'layn Str > Haste > Crit > Mastery > Vers; Deathbringer Str > Crit > Mastery > Vers > Haste.
-- Method 12.1.5: San'layn Haste > Crit=Vers=Mastery; Deathbringer Crit > Vers=Mastery > Haste.
-- IV/Method do not split raid vs M+, so st == aoe.
-- Set (unquantified overall): 2pc Death Strike -> Blood Debt, up to 5% Str (+10% Str 10s at 10 stacks).
ns.SpecData[250] = {
  name = "Blood", class = "DEATHKNIGHT", role = "TANK",
  primary = "str",
  weights = {
    st  = { primary = 1.00, haste = 0.60, crit = 0.50, mastery = 0.44, vers = 0.44 },
    aoe = { primary = 1.00, haste = 0.60, crit = 0.50, mastery = 0.44, vers = 0.44 },
  },
  priority = {
    st  = { "str", "haste", "crit", "mastery", "vers" },
    aoe = { "str", "haste", "crit", "mastery", "vers" },
  },
  talents = {
    { name = "Deathbringer (hero tree)", profile = "both", stat = "haste", mult = 0.40,
      note = "Deathbringer avoids Haste (none of its damage uses it) and prefers Crit > Mastery/Vers > Haste (Exterminate, Reaper's Mark)." },
    { name = "San'layn (hero tree)", profile = "both", stat = "haste", mult = 1.00,
      note = "Haste worth stacking to ~30% unbuffed (Essence of the Blood Queen, Gift of the San'layn)." },
    { name = "Bloody Reflection", profile = "both", stat = "mastery", mult = 1.00,
      note = "Raises Mastery: Blood Shield cap to 65%; Mastery worth less as damage taken rises (shield cap hit sooner)." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.icy-veins.com/wow/blood-death-knight-pve-tank-stat-priority ; https://www.method.gg/guides/blood-death-knight/stats-races-and-consumables",
}

-- Frost: IV 12.1.7 Crit > Haste > Mastery > Vers (no split). Method 12.1.5 Crit > Mastery >= Haste > Vers,
-- Mastery "pulls ahead of Haste" in multi-target -> used for aoe. Deathbringer slightly lowers Haste.
-- Set: 2pc Freezing Tempest +1-2% attack speed & +2-4% Icy Death Torrent dmg per stack; 4pc Remorseless Winter ticks 25% faster.
ns.SpecData[251] = {
  name = "Frost", class = "DEATHKNIGHT", role = "DAMAGER",
  primary = "str",
  weights = {
    st  = { primary = 1.00, crit = 0.60, haste = 0.52, mastery = 0.45, vers = 0.38 },
    aoe = { primary = 1.00, crit = 0.60, mastery = 0.52, haste = 0.46, vers = 0.38 },
  },
  priority = {
    st  = { "str", "crit", "haste", "mastery", "vers" },
    aoe = { "str", "crit", "mastery", "haste", "vers" },
  },
  talents = {
    { name = "Deathbringer (hero tree)", profile = "both", stat = "haste", mult = 0.90,
      note = "Slightly lower Haste priority with Deathbringer; sim to balance (Icy Veins)." },
    { name = "Killing Machine generators", profile = "both", stat = "crit", mult = 0.95,
      note = "Manual Killing Machine generators guarantee crits and slightly reduce Crit's value." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.icy-veins.com/wow/frost-death-knight-pve-dps-stat-priority ; https://www.method.gg/guides/frost-death-knight/stats-races-and-consumables",
}

-- Unholy: IV 12.1.5 Crit > Mastery > Haste > Vers ("Crit, Mastery, Haste all well ahead of Vers").
-- Method 12.1.5: Crit > Mastery => Haste > Vers (same for ST and AoE). games.gg: Mastery gains with target count.
-- Set: 4pc Necrotic Bolt / Withering Grasp +130-155% vs targets <35% health (sources disagree); 2pc unquantified.
ns.SpecData[252] = {
  name = "Unholy", class = "DEATHKNIGHT", role = "DAMAGER",
  primary = "str",
  weights = {
    st  = { primary = 1.00, crit = 0.60, mastery = 0.50, haste = 0.46, vers = 0.38 },
    aoe = { primary = 1.00, crit = 0.58, mastery = 0.54, haste = 0.46, vers = 0.38 },
  },
  priority = {
    st  = { "str", "crit", "mastery", "haste", "vers" },
    aoe = { "str", "crit", "mastery", "haste", "vers" },
  },
  talents = {
    { name = "Crit damage talents", profile = "both", stat = "crit", mult = 1.05,
      note = "Several Crit-damage talents in the tree make Crit the top secondary (Method)." },
    { name = "Commander of the Dead", profile = "both", stat = "mastery", mult = 0.95,
      note = "Commander of the Dead interactions were removed from Mastery in 12.1 (Icy Veins changelog)." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.icy-veins.com/wow/unholy-death-knight-pve-dps-stat-priority ; https://www.method.gg/guides/unholy-death-knight/stats-races-and-consumables ; https://games.gg/world-of-warcraft/guides/unholy-dk-guide-world-of-warcraft-midnight-season-2-rotation-stats/",
}

-- ===================== SHAMAN =====================

-- Elemental: IV 12.1.7 Mastery > Haste > Crit > Vers (no ST/AoE split).
-- Method 12.1.5: Farseer Mastery > Haste >= Crit > Vers; Stormbringer Mastery > Crit > Haste > Vers; Mastery lead small after 12.1 Overload nerf.
-- Set: 2pc Earth Shock/Earthquake/Elemental Blast +25%; 4pc next 2 LB/CL/Lava Burst +25% after Stormkeeper/Ascendance.
ns.SpecData[262] = {
  name = "Elemental", class = "SHAMAN", role = "DAMAGER",
  primary = "int",
  weights = {
    st  = { primary = 1.00, mastery = 0.60, haste = 0.52, crit = 0.46, vers = 0.38 },
    aoe = { primary = 1.00, mastery = 0.60, haste = 0.52, crit = 0.46, vers = 0.38 },
  },
  priority = {
    st  = { "int", "mastery", "haste", "crit", "vers" },
    aoe = { "int", "mastery", "haste", "crit", "vers" },
  },
  talents = {
    { name = "Mountains Will Fall", profile = "both", stat = "mastery", mult = 1.05,
      note = "Mastery also applies to spenders. Mastery hard cap 100%; soft cap ~86% with Elemental Blast, ~76% with Root Warden's Regalia set." },
    { name = "Elemental Fury / Primordial Fury / Feedback Loop", profile = "both", stat = "crit", mult = 1.10,
      note = "Crits deal >3x damage; Stormbringer tree ranks Crit above Haste (Method)." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.icy-veins.com/wow/elemental-shaman-pve-dps-statistics-priority ; https://www.method.gg/guides/elemental-shaman/stats-races-and-consumables",
}

-- Enhancement: IV 12.1.7 (item level first). Stormbringer: Crit > Mastery ~ Haste (kept close) > Vers.
-- Totemic: Mastery > Haste > Crit > Vers. Weights below follow Stormbringer; hero tree not detectable here.
-- Set: 4pc Crash Lightning +8% dmg per stack (up to 5) after Fire Nova; 2pc Fire Nova +200% to primary.
ns.SpecData[263] = {
  name = "Enhancement", class = "SHAMAN", role = "DAMAGER",
  primary = "agi",
  weights = {
    st  = { primary = 1.00, crit = 0.54, mastery = 0.50, haste = 0.48, vers = 0.38 },
    aoe = { primary = 1.00, crit = 0.54, mastery = 0.50, haste = 0.48, vers = 0.38 },
  },
  priority = {
    st  = { "agi", "crit", "mastery", "haste", "vers" },
    aoe = { "agi", "crit", "mastery", "haste", "vers" },
  },
  talents = {
    { name = "Totemic (hero tree)", profile = "both", stat = "mastery", mult = 1.10,
      note = "Totemic order is Mastery > Haste > Crit > Vers; Haste feeds Maelstrom Weapon / Totemic Momentum." },
    { name = "Storm's Wrath", profile = "both", stat = "mastery", mult = 1.05,
      note = "+150% chance to proc Stormsurge / Windfury Weapon from Mastery-converted chance." },
    { name = "Overcharge (Stormbringer)", profile = "both", stat = "crit", mult = 1.05,
      note = "Crit scales Overcharge; Potion of Recklessness should trigger Crit." },
  },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "https://icy-veins.com/wow/enhancement-shaman-pve-dps-stat-priority",
}

-- Restoration: Method 12.1.5 Raid Int > Crit > Vers = Haste > Mastery; M+ Int > Crit = Vers = Haste > Mastery.
-- IV (12.1, Aug) Crit > Vers > Haste > Mastery, Haste especially strong in M+/short fights.
ns.SpecData[264] = {
  name = "Restoration", class = "SHAMAN", role = "HEALER",
  primary = "int",
  weights = {
    st  = { primary = 1.00, crit = 0.60, vers = 0.50, haste = 0.50, mastery = 0.38 },
    aoe = { primary = 1.00, crit = 0.55, vers = 0.55, haste = 0.55, mastery = 0.38 },
  },
  priority = {
    st  = { "int", "crit", "vers", "haste", "mastery" },
    aoe = { "int", "crit", "vers", "haste", "mastery" },
  },
  talents = {
    { name = "Resurgence", profile = "both", stat = "crit", mult = 1.05,
      note = "Crit returns mana with Resurgence." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.method.gg/guides/restoration-shaman/stats-races-and-consumables ; https://www.icy-veins.com/wow/restoration-shaman-pve-healing-stat-priority",
}

-- ===================== MAGE =====================

-- Arcane: IV 12.1.7 (Nov 30) Haste > Crit > Mastery > Vers (secondaries "very close").
-- Method 12.1.5 disagrees: Haste > Vers > Crit > Mastery. IV order used.
-- Set: 2pc Arcane Missiles +1 missile and +20-25% dmg (sources differ); 4pc stacking Arcane Blast buff up to 40%.
ns.SpecData[62] = {
  name = "Arcane", class = "MAGE", role = "DAMAGER",
  primary = "int",
  weights = {
    st  = { primary = 1.00, haste = 0.55, crit = 0.50, mastery = 0.46, vers = 0.42 },
    aoe = { primary = 1.00, haste = 0.55, crit = 0.50, mastery = 0.46, vers = 0.42 },
  },
  priority = {
    st  = { "int", "haste", "crit", "mastery", "vers" },
    aoe = { "int", "haste", "crit", "mastery", "vers" },
  },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "https://www.icy-veins.com/wow/arcane-mage-pve-dps-stat-priority ; https://www.method.gg/guides/arcane-mage/stats-races-and-consumables",
}

-- Fire: Method 12.1.7 (Dec 3) Int > Haste > Vers > Mastery > Crit (Haste "by far the most important").
-- IV page is only Midnight pre-patch 12.0 (Haste > Mastery > Crit > Vers); Method used. Mastery (Ignite) better for cleave.
-- Set: 2pc Pyroclasm makes Flamestrike/Pyroblast always crit; 4pc -20% cast time, +25% bonus.
ns.SpecData[63] = {
  name = "Fire", class = "MAGE", role = "DAMAGER",
  primary = "int",
  weights = {
    st  = { primary = 1.00, haste = 0.70, vers = 0.52, mastery = 0.46, crit = 0.40 },
    aoe = { primary = 1.00, haste = 0.70, mastery = 0.52, vers = 0.48, crit = 0.40 },
  },
  priority = {
    st  = { "int", "haste", "vers", "mastery", "crit" },
    aoe = { "int", "haste", "mastery", "vers", "crit" },
  },
  talents = {
    { name = "Combustion", profile = "both", stat = "crit", mult = 1.10,
      note = "Combustion converts Crit into Mastery while active, so Crit keeps some value." },
    { name = "Overflowing Energy / Critical Mass", profile = "both", stat = "crit", mult = 0.90,
      note = "Talents raise base crit (IV pre-patch page), so low Crit rating is viable." },
  },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "https://method.gg/guides/fire-mage/stats-races-and-consumables ; https://www.icy-veins.com/wow/fire-mage-pve-dps-stat-priority",
}

-- Frost: IV 12.1 (Aug) Int > Mastery > Crit > Haste > Vers; Method 12.1.5 Mastery = Crit > Haste > Vers. No ST/AoE split.
-- Set: 2pc Glacial Spike +20%; 4pc Shatter +5%.
ns.SpecData[64] = {
  name = "Frost", class = "MAGE", role = "DAMAGER",
  primary = "int",
  weights = {
    st  = { primary = 1.00, mastery = 0.60, crit = 0.56, haste = 0.46, vers = 0.38 },
    aoe = { primary = 1.00, mastery = 0.60, crit = 0.56, haste = 0.46, vers = 0.38 },
  },
  priority = {
    st  = { "int", "mastery", "crit", "haste", "vers" },
    aoe = { "int", "mastery", "crit", "haste", "vers" },
  },
  talents = {
    { name = "Haste/Crit/Mastery convergence", profile = "both", stat = "haste", mult = 1.00,
      note = "Icy Veins: Haste, Crit and Mastery trend toward equal weight as gear improves." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.icy-veins.com/wow/frost-mage-pve-dps-stat-priority ; https://www.method.gg/guides/frost-mage/stats-races-and-consumables",
}

-- ===================== WARLOCK =====================

-- Affliction: Method 12.1.7 (Dec 5) ST Crit > Haste = Mastery > Vers; AoE Haste = Crit > Mastery > Vers.
-- IV page is 12.0.1 (Mastery & Haste > Crit > Vers); Method used (newer).
-- Set: 2pc Corruption/Wither +25%, Agony +15%; 4pc +2% dmg per active UA (max 6%).
ns.SpecData[265] = {
  name = "Affliction", class = "WARLOCK", role = "DAMAGER",
  primary = "int",
  weights = {
    st  = { primary = 1.00, crit = 0.58, haste = 0.50, mastery = 0.50, vers = 0.38 },
    aoe = { primary = 1.00, haste = 0.58, crit = 0.58, mastery = 0.48, vers = 0.38 },
  },
  priority = {
    st  = { "int", "crit", "haste", "mastery", "vers" },
    aoe = { "int", "haste", "crit", "mastery", "vers" },
  },
  talents = {
    { name = "Seed of Corruption (AoE)", profile = "aoe", stat = "haste", mult = 1.10,
      note = "Haste yields more shards and more Seed of Corruption casts in multi-target." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://method.gg/guides/affliction-warlock/stats-races-and-consumables ; https://www.icy-veins.com/wow/affliction-warlock-pve-dps-statistics-priority",
}

-- Demonology: Method 12.1.5 Int >>> Crit > Haste / Mastery > Vers (no split). IV (12.1, Aug) page is garbled
-- (Haste to 22%, Crit, Mastery, Haste, Vers; Mastery matters more in multi-target) -> used only for aoe nuance.
-- Set: 2pc Wild Imp +10%, Implosion +20%; 4pc imps may Implode (250-350% effectiveness, sources differ).
ns.SpecData[266] = {
  name = "Demonology", class = "WARLOCK", role = "DAMAGER",
  primary = "int",
  weights = {
    st  = { primary = 1.00, crit = 0.70, haste = 0.48, mastery = 0.48, vers = 0.36 },
    aoe = { primary = 1.00, crit = 0.66, mastery = 0.52, haste = 0.48, vers = 0.36 },
  },
  priority = {
    st  = { "int", "crit", "haste", "mastery", "vers" },
    aoe = { "int", "crit", "mastery", "haste", "vers" },
  },
  talents = {
    { name = "Demonic Brutality", profile = "both", stat = "crit", mult = 1.10,
      note = "Further increases the effect of Crit (Method)." },
    { name = "Improved Demonic Tactics", profile = "both", stat = "crit", mult = 1.05,
      note = "Crit synergy, but Method says it is not currently played." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://method.gg/guides/demonology-warlock/stats-races-and-consumables ; https://www.icy-veins.com/wow/demonology-warlock-pve-dps-stat-priority",
}

-- Destruction: Method 12.1.5 Haste > Crit = Mastery >> Vers (ST and AoE the same). IV 12.1 (Aug): Haste, Crit, Mastery, Vers
-- (stat priority list garbled; secondaries close, balance preferred).
-- Set: 2pc Incinerate +25%; 4pc Echo of Sargeras targets take +6% spell damage for 6s.
ns.SpecData[267] = {
  name = "Destruction", class = "WARLOCK", role = "DAMAGER",
  primary = "int",
  weights = {
    st  = { primary = 1.00, haste = 0.62, crit = 0.52, mastery = 0.52, vers = 0.30 },
    aoe = { primary = 1.00, haste = 0.62, crit = 0.52, mastery = 0.52, vers = 0.30 },
  },
  priority = {
    st  = { "int", "haste", "crit", "mastery", "vers" },
    aoe = { "int", "haste", "crit", "mastery", "vers" },
  },
  talents = {
    { name = "Ruin", profile = "both", stat = "crit", mult = 1.10,
      note = "Destruction spell crit damage +30%." },
    { name = "Chaos Incarnate", profile = "both", stat = "mastery", mult = 1.05,
      note = "Guarantees spell damage increase of at least 70% of Mastery." },
    { name = "Mark of Peroth'arn", profile = "both", stat = "crit", mult = 1.05,
      note = "Raises Wither / Blackened Soul crit damage to 215% / 225%." },
    { name = "Conflagration of Chaos", profile = "both", stat = "crit", mult = 1.03,
      note = "Conflagrate and Shadowburn crit like Chaos Bolt (adds Crit value)." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.method.gg/guides/destruction-warlock/stats-races-and-consumables ; https://www.icy-veins.com/wow/destruction-warlock-pve-dps-stat-priority",
}

-- ===================== MONK =====================

-- Brewmaster: Method 12.1.7 (Dec 5) Agi >> Crit = Vers > Mastery >> Haste (no raid/M+ split; item level king).
-- IV 12.1 (Aug) defensive: Crit > Vers > Mastery > Haste; damage-focused: Crit > Mastery > Vers > Haste.
-- Raid/st = defensive order, M+/aoe = damage-focused order (IV).
-- Set: 4pc ignited Keg Smash -> +8% physical damage taken by enemies; 2pc/4pc values mostly unquantified.
ns.SpecData[268] = {
  name = "Brewmaster", class = "MONK", role = "TANK",
  primary = "agi",
  weights = {
    st  = { primary = 1.00, crit = 0.58, vers = 0.52, mastery = 0.44, haste = 0.26 },
    aoe = { primary = 1.00, crit = 0.58, mastery = 0.50, vers = 0.46, haste = 0.26 },
  },
  priority = {
    st  = { "agi", "crit", "vers", "mastery", "haste" },
    aoe = { "agi", "crit", "mastery", "vers", "haste" },
  },
  talents = {
    { name = "Celestial Fortune", profile = "both", stat = "crit", mult = 1.10,
      note = "Crit gives chance of extra healing received and boosts absorbs." },
    { name = "One Versus Many (Shado-Pan)", profile = "both", stat = "crit", mult = 1.05,
      note = "Auto-attack crits generate more Flurry Charges." },
    { name = "Elusive Footwork", profile = "both", stat = "crit", mult = 1.03,
      note = "Benefits from Blackout Kick crits." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://method.gg/guides/brewmaster-monk/stats-races-and-consumables ; https://icy-veins.com/wow/brewmaster-monk-pve-tank-stat-priority",
}

-- Windwalker: Method 12.1.5 (Oct 14) Agi > Haste > Mastery = Crit >>> Vers (no split).
-- IV page is stale (11.2): Mastery = Haste > Vers = Crit - not used.
-- Set: 4pc each Fists of Fury strike boosts next RSK/SCK (+10-20% per stack, up to 6; sources differ); 2pc extra FoF strike 50%.
ns.SpecData[269] = {
  name = "Windwalker", class = "MONK", role = "DAMAGER",
  primary = "agi",
  weights = {
    st  = { primary = 1.00, haste = 0.62, mastery = 0.52, crit = 0.52, vers = 0.28 },
    aoe = { primary = 1.00, haste = 0.62, mastery = 0.52, crit = 0.52, vers = 0.28 },
  },
  priority = {
    st  = { "agi", "haste", "mastery", "crit", "vers" },
    aoe = { "agi", "haste", "mastery", "crit", "vers" },
  },
  talents = {
    { name = "Fists of Fury / Rising Sun Kick CDR", profile = "both", stat = "haste", mult = 1.05,
      note = "Haste reduces Fists of Fury and Rising Sun Kick cooldowns (Icy Veins, 11.2)." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.method.gg/guides/windwalker-monk/stats-races-and-consumables",
}

-- Mistweaver: Method 12.1.7 (Dec 7) Haste > Crit = Vers > Mastery (raid and M+ identical).
-- IV page is stale (11.1.7): raid Haste > Crit > Vers >= Mastery; M+ Haste > Crit >= Mastery > Vers.
-- Set: 2pc Rising Sun Kick +30%, Rushing Wind Kick healing +100%; 4pc unquantified.
ns.SpecData[270] = {
  name = "Mistweaver", class = "MONK", role = "HEALER",
  primary = "int",
  weights = {
    st  = { primary = 1.00, haste = 0.62, crit = 0.52, vers = 0.52, mastery = 0.38 },
    aoe = { primary = 1.00, haste = 0.62, crit = 0.52, vers = 0.52, mastery = 0.38 },
  },
  priority = {
    st  = { "int", "haste", "crit", "vers", "mastery" },
    aoe = { "int", "haste", "crit", "vers", "mastery" },
  },
  talents = {
    { name = "Misty Peaks / Rapid Diffusion", profile = "both", stat = "haste", mult = 1.10,
      note = "Both benefit from Haste." },
    { name = "Life Cocoon / Chi Cocoon / Yu'lon's Grace", profile = "both", stat = "vers", mult = 1.10,
      note = "Absorbs scale with Versatility and player health." },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://method.gg/guides/mistweaver-monk/stats-races-and-consumables ; https://icy-veins.com/wow/mistweaver-monk-pve-healing-stat-priority",
}

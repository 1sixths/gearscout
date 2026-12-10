local ADDON, ns = ...
ns.SpecData = ns.SpecData or {}
-- Midnight Season 2 (patch 12.1.x) stat data: DRUID, DEMONHUNTER, EVOKER. Generated 2026-12-09.

-- DRUID ------------------------------------------------------------------
-- Balance: Icy Veins gives one order per hero talent (not per target count).
-- st = Elune's Chosen order, aoe = Keeper of the Grove order.
ns.SpecData[102] = {
  name = "Balance", class = "DRUID", role = "DAMAGER", primary = "int",
  weights = {
    st  = { primary = 1.00, mastery = 0.58, haste = 0.50, crit = 0.43, vers = 0.36 },
    aoe = { primary = 1.00, mastery = 0.58, crit = 0.50, haste = 0.43, vers = 0.36 },
  },
  priority = {
    st  = { "int", "mastery", "haste", "crit", "vers" },
    aoe = { "int", "mastery", "crit", "haste", "vers" },
  },
  talents = {
    { name = "Ascendant Eclipses", profile = "aoe", stat = "crit", mult = 1.05, note = "Crit pairs with the Eclipse DoT (Icy Veins); multiplier is an estimate" },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.icy-veins.com/wow/balance-druid-pve-dps-stat-priority",
}

ns.SpecData[103] = {
  name = "Feral", class = "DRUID", role = "DAMAGER", primary = "agi",
  weights = {
    st  = { primary = 1.00, mastery = 0.58, haste = 0.50, crit = 0.43, vers = 0.36 },
    aoe = { primary = 1.00, mastery = 0.58, crit = 0.50, haste = 0.43, vers = 0.36 },
  },
  priority = {
    st  = { "agi", "mastery", "haste", "crit", "vers" },
    aoe = { "agi", "mastery", "crit", "haste", "vers" },
  },
  talents = {
    { name = "Predator", profile = "both", stat = "haste", mult = 1.10, note = "Haste adds 40% of Haste% to combo point generator damage; multiplier is an estimate" },
    { name = "Druid of the Claw", profile = "aoe", stat = "crit", mult = 1.05, note = "Crit more important in AoE with this hero talent" },
  },
  set = { two = nil, four = nil },
  confidence = "high",
  source = "https://icy-veins.com/wow/feral-druid-pve-dps-stat-priority (12.1.7, S2); https://method.gg/guides/feral-druid/stats-races-and-consumables",
}

-- Guardian: Icy Veins (12.1, Aug 2026) splits by goal, not raid/M+: survivability vs damage.
ns.SpecData[104] = {
  name = "Guardian", class = "DRUID", role = "TANK", primary = "agi",
  weights = {
    st  = { primary = 1.00, haste = 0.52, vers = 0.47, mastery = 0.43, crit = 0.38 },
    aoe = { primary = 1.00, haste = 0.52, vers = 0.47, crit = 0.43, mastery = 0.38 },
  },
  priority = {
    st  = { "agi", "haste", "vers", "mastery", "crit" },
    aoe = { "agi", "haste", "vers", "crit", "mastery" },
  },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "https://www.icy-veins.com/wow/guardian-druid-pve-tank-stat-priority (12.1, Aug 2026; all secondaries close); archon Guardian raid page 12.0.5: Haste > Mastery/Crit > Vers",
}

ns.SpecData[105] = {
  name = "Restoration", class = "DRUID", role = "HEALER", primary = "int",
  weights = {
    st  = { primary = 1.00, haste = 0.58, mastery = 0.50, vers = 0.43, crit = 0.36 },
    aoe = { primary = 1.00, mastery = 0.58, haste = 0.50, vers = 0.43, crit = 0.36 },
  },
  priority = {
    st  = { "int", "haste", "mastery", "vers", "crit" },
    aoe = { "int", "mastery", "haste", "vers", "crit" },
  },
  talents = {
    { name = "Lycara's Teachings", profile = "both", stat = "haste", mult = 1.0, note = "Multiplicative Haste bonus, taken in all builds; does not count toward DR breakpoints" },
    { name = "Abundance", profile = "both", stat = "crit", mult = 0.85, note = "Regrowth already has very high crit chance, so Crit ranks last; multiplier is an estimate" },
  },
  set = { two = nil, four = nil },
  confidence = "high",
  source = "https://www.icy-veins.com/wow/restoration-druid-pve-healing-stat-priority (12.1.7, reviewed 2026-11-30)",
}

-- DEMON HUNTER -----------------------------------------------------------
-- Havoc: Icy Veins gives one order for all target counts.
ns.SpecData[577] = {
  name = "Havoc", class = "DEMONHUNTER", role = "DAMAGER", primary = "agi",
  weights = {
    st  = { primary = 1.00, crit = 0.55, mastery = 0.50, haste = 0.42, vers = 0.35 },
    aoe = { primary = 1.00, crit = 0.55, mastery = 0.50, haste = 0.42, vers = 0.35 },
  },
  priority = {
    st  = { "agi", "crit", "mastery", "haste", "vers" },
    aoe = { "agi", "crit", "mastery", "haste", "vers" },
  },
  talents = {
    { name = "Know Your Enemy", profile = "both", stat = "crit", mult = 1.10, note = "Converts crit chance into crit damage, also applies to trinkets/procs; multiplier is an estimate" },
    { name = "Demon Blades", profile = "both", stat = "haste", mult = 1.0, note = "Haste linked to Fury generation" },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://icy-veins.com/wow/havoc-demon-hunter-pve-dps-stat-priority (12.1.7, 2026-11-30)",
}

-- Vengeance: no 12.1 tank-specific priority could be fetched (Icy Veins/Method blocked).
-- Order taken from Noxxic single-target SimC weights (Agi 39.8, Crit 26.8, Vers 25.2, Mastery 24.9, Haste 21.0).
ns.SpecData[581] = {
  name = "Vengeance", class = "DEMONHUNTER", role = "TANK", primary = "agi",
  weights = {
    st  = { primary = 1.00, crit = 0.67, vers = 0.63, mastery = 0.62, haste = 0.53 },
    aoe = { primary = 1.00, crit = 0.67, vers = 0.63, mastery = 0.62, haste = 0.53 },
  },
  priority = {
    st  = { "agi", "crit", "vers", "mastery", "haste" },
    aoe = { "agi", "crit", "vers", "mastery", "haste" },
  },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "https://www.noxxic.com/wow/guide/vengeance-demon-hunter/stat-priority (12.1.7, damage sims only; survival value not modelled)",
}

-- Devourer: int-based DPS (Midnight). Spec ID not verified from a source; keyed by name per schema.
-- Icy Veins gives one order per hero talent (both identical). Haste devalued by free Haste (Void-Scarred) and DR.
ns.SpecData["DEMONHUNTER:Devourer"] = {
  name = "Devourer", class = "DEMONHUNTER", role = "DAMAGER", primary = "int",
  weights = {
    st  = { primary = 1.00, mastery = 0.58, haste = 0.50, crit = 0.43, vers = 0.36 },
    aoe = { primary = 1.00, mastery = 0.58, haste = 0.50, crit = 0.43, vers = 0.36 },
  },
  priority = {
    st  = { "int", "mastery", "haste", "crit", "vers" },
    aoe = { "int", "mastery", "haste", "crit", "vers" },
  },
  talents = {
    { name = "Calamitous", profile = "both", stat = "crit", mult = 1.40, note = "Crit damage 200% -> 240%" },
    { name = "Flamebound", profile = "both", stat = "crit", mult = 1.10, note = "Void-Scarred: Hungering Slash +125% crit damage; multiplier is an estimate" },
    { name = "Void-Scarred free Haste", profile = "both", stat = "haste", mult = 0.90, note = "Cantrips grant free Haste so rating is worth less; multiplier is an estimate" },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://www.icy-veins.com/wow/devourer-demon-hunter-pve-dps-stat-priority (12.1.7, Season 2)",
}

-- EVOKER -----------------------------------------------------------------
-- Devastation: sources disagree. Icy Veins (12.1, Aug 2026): ilvl > Crit > Haste > Mastery > Vers.
-- Method (12.1.5): Crit > Haste = Mastery > Vers. Noxxic (sim, 12.1.7): Crit > Vers > Haste > Mastery.
ns.SpecData[1467] = {
  name = "Devastation", class = "EVOKER", role = "DAMAGER", primary = "int",
  weights = {
    st  = { primary = 1.00, crit = 0.55, haste = 0.47, mastery = 0.42, vers = 0.35 },
    aoe = { primary = 1.00, crit = 0.55, haste = 0.47, mastery = 0.42, vers = 0.35 },
  },
  priority = {
    st  = { "int", "crit", "haste", "mastery", "vers" },
    aoe = { "int", "crit", "haste", "mastery", "vers" },
  },
  talents = {
    { name = "Spellweaver's Dominance", profile = "both", stat = "crit", mult = 1.20, note = "Crit damage 200% -> 220% (Icy Veins; Method says 230%)" },
    { name = "Tyranny", profile = "both", stat = "mastery", mult = 1.0, note = "Full Giantkiller Mastery during Dragonrage" },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://icy-veins.com/wow/devastation-evoker-pve-dps-stat-priority; https://www.method.gg/guides/devastation-evoker/stats-races-and-consumables; https://www.noxxic.com/wow/guide/devastation-evoker/stat-priority",
}

-- Preservation: Icy Veins gives the same order for raid and M+ (M+ may trade Mastery for Crit/Haste).
ns.SpecData[1468] = {
  name = "Preservation", class = "EVOKER", role = "HEALER", primary = "int",
  weights = {
    st  = { primary = 1.00, mastery = 0.58, crit = 0.50, haste = 0.43, vers = 0.36 },
    aoe = { primary = 1.00, mastery = 0.58, crit = 0.50, haste = 0.43, vers = 0.36 },
  },
  priority = {
    st  = { "int", "mastery", "crit", "haste", "vers" },
    aoe = { "int", "mastery", "crit", "haste", "vers" },
  },
  talents = {
    { name = "Double-time", profile = "both", stat = "crit", mult = 1.05, note = "Chronowarden: Dream/Fire Breath extend on crit; multiplier is an estimate" },
  },
  set = { two = nil, four = nil },
  confidence = "medium",
  source = "https://icy-veins.com/wow/preservation-evoker-pve-healing-stat-priority (12.1, 2026-08-10); noxxic derived order Crit>=Haste>Vers>Mastery disagrees",
}

-- Augmentation: NO 12.1 source could be fetched. Placeholder order, low confidence.
ns.SpecData[1473] = {
  name = "Augmentation", class = "EVOKER", role = "DAMAGER", primary = "int",
  weights = {
    st  = { primary = 1.00, mastery = 0.55, crit = 0.50, haste = 0.45, vers = 0.38 },
    aoe = { primary = 1.00, mastery = 0.55, crit = 0.50, haste = 0.45, vers = 0.38 },
  },
  priority = {
    st  = { "int", "mastery", "crit", "haste", "vers" },
    aoe = { "int", "mastery", "crit", "haste", "vers" },
  },
  set = { two = nil, four = nil },
  confidence = "low",
  source = "unverified placeholder (icy-veins/method Augmentation pages could not be fetched)",
}

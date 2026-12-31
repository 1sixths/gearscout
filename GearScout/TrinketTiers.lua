local ADDON, ns = ...

-- Guide trinket rankings for the specs that have no public sim charts (healers and a few others). The weekly update
-- edits this file by hand. Item IDs only; names are in the comments. st = raid, aoe = dungeons (left out when the
-- guide has one list for both). Tiers go from S (best) to F.
ns.TrinketTiers = {
  updated = "2026-12-30",
  specs = {
    [65] = { -- Holy Paladin
      src = "https://www.icy-veins.com/wow/holy-paladin-pve-healing-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "One list; Tendril marked M+ only, so only in aoe. Seed also shown in D on page; kept C.",
      st = {
        S = { -- Soulcoiler Ritual Vessel
          270162 },
        A = { -- Gebbo's Bottomless Bag, Wavecaller's Seastone, Lightspire Core, Drum of Renewed Bonds, Ruby Whelp Shell, Hex Lord's Dooming Idol
          270164, 270167, 250214, 248583, 193757, 270169 },
        B = { -- Effigy of Ula'tek's Faithful, Glorious Crusader's Keepsake, Vile Vial of Volatile Venom, Gaze of the Alnseer
          274493, 251792, 273796, 249343 },
        C = { -- Seed of Radiant Hope, Mycolic Medicine, Unstable Felheart Crystal
          250254, 250248, 250255 },
        D = { -- Preternatural Antivenom, Crucible of Erratic Energies, Cosmic Bell
          270171, 264507, 264701 },
      },
      aoe = {
        S = { -- Soulcoiler Ritual Vessel, Twisted Horror's Tendril
          270162, 281215 },
        A = { -- Gebbo's Bottomless Bag, Wavecaller's Seastone, Lightspire Core, Drum of Renewed Bonds, Ruby Whelp Shell, Hex Lord's Dooming Idol
          270164, 270167, 250214, 248583, 193757, 270169 },
        B = { -- Effigy of Ula'tek's Faithful, Glorious Crusader's Keepsake, Vile Vial of Volatile Venom, Gaze of the Alnseer
          274493, 251792, 273796, 249343 },
        C = { -- Seed of Radiant Hope, Mycolic Medicine, Unstable Felheart Crystal
          250254, 250248, 250255 },
        D = { -- Preternatural Antivenom, Crucible of Erratic Energies, Cosmic Bell
          270171, 264507, 264701 },
      },
    },
    [102] = { -- Balance Druid
      src = "https://www.icy-veins.com/wow/balance-druid-pve-dps-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "One list for raid and M+.",
      st = {
        S = { -- Twisted Horror's Tendril, Vile Vial of Volatile Venom, Wavecaller's Seastone
          281215, 273796, 270167 },
        A = { -- Gebbo's Bottomless Bag, Freightrunner's Flask, Hex Lord's Dooming Idol
          270164, 250215, 270169 },
        B = { -- Vexhul's Everflowing Gland, Sapling of the Dawnroot, Mindpiercer's Sigil, Lightspire Core, Fang of Umbral Malignance
          270170, 250259, 250224, 250214, 270161 },
        C = { -- Ruby Whelp Shell, Knot of Writhing Serpents, Stormbound Emblem of Dazar, Sethraliss' Defiled Relic, Font of Venomous Rage
          193757, 273794, 273649, 158368, 270168 },
      },
    },
    [104] = { -- Guardian Druid
      src = "https://www.icy-veins.com/wow/guardian-druid-pve-tank-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "One list for raid and M+.",
      st = {
        S = { -- Voracious Heart of Ula'tek, Zul'jin's Guillotine Technique, Font of Venomous Rage, Gebbo's Bottomless Bag, Vile Vial of Volatile Venom, Tumor of the Swarm, Keeper's Seething Core
          270175, 270173, 270168, 270164, 273796, 250245, 270165 },
        A = { -- Lustrous Golden Plumage, Vashnik's Sanguine Rancor, First Mate's Shellward, Tattered Amani War Banner
          159617, 270166, 270160, 273797 },
        B = { -- Permafrost Essence, Freightrunner's Flask, Manaheart's Binding Flame, Resonant Bellowstone, Sapling of the Dawnroot, Lightspire Core, Idol of the Howling Nexus, Void Execution Mandate
          250244, 250215, 250243, 250228, 250259, 250214, 270174, 250225 },
        C = { -- Mchimba's Ritual Bandages, Ruby Whelp Shell
          159618, 193757 },
        D = { -- Tiny Electromental in a Jar
          158374 },
      },
    },
    [105] = { -- Restoration Druid
      src = "https://www.icy-veins.com/wow/restoration-druid-pve-healing-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "One list for raid and M+.",
      st = {
        S = { -- Soulcoiler Ritual Vessel, Wavecaller's Seastone, Gebbo's Bottomless Bag
          270162, 270167, 270164 },
        A = { -- Hex Lord's Dooming Idol, Sigil of the Impending Eclipse, Lightspire Core, Drum of Renewed Bonds, Glorious Crusader's Keepsake
          270169, 280835, 250214, 248583, 251792 },
        B = { -- Ruby Whelp Shell, Stormbound Emblem of Dazar, Mycolic Medicine, Unstable Felheart Crystal, Preternatural Antivenom
          193757, 273649, 250248, 250255, 270171 },
        C = { -- Seed of Radiant Hope, Vile Vial of Volatile Venom
          250254, 273796 },
        D = { -- Crucible of Erratic Energies, Cosmic Bell
          264507, 264701 },
        F = { -- Kyrakka's Searing Embers
          193748 },
      },
    },
    [256] = { -- Discipline Priest
      src = "https://www.icy-veins.com/wow/discipline-priest-pve-healing-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "One list. Hex Lord's Idol only competitive at elevated item level; Drum set to Haste.",
      st = {
        S = { -- Wavecaller's Seastone, Soulcoiler Ritual Vessel, Sigil of the Impending Eclipse, Gebbo's Bottomless Bag, Hex Lord's Dooming Idol, Twisted Horror's Tendril
          270167, 270162, 280835, 270164, 270169, 281215 },
        A = { -- Glorious Crusader's Keepsake, Drum of Renewed Bonds, Ruby Whelp Shell, Lightspire Core
          251792, 248583, 193757, 250214 },
        B = { -- Venomous Gladiator's Insignia of Alacrity, Stormbound Emblem of Dazar, Gaze of the Alnseer, Volatile Void Suffuser, Vile Vial of Volatile Venom, Heart of Wind, Freightrunner's Flask
          270603, 273649, 249343, 249341, 273796, 250256, 250215 },
        C = { -- Mycolic Medicine, Sporelord's Mycelial Insignia, Unstable Felheart Crystal, Seed of Radiant Hope, Emerald Coach's Whistle
          250248, 268292, 250255, 250254, 193718 },
        D = { -- Mindpiercer's Sigil, Fang of Umbral Malignance, Vexhul's Everflowing Gland, Knot of Writhing Serpents, Sapling of the Dawnroot, Sethraliss' Defiled Relic, Preternatural Antivenom
          250224, 270161, 270170, 273794, 250259, 158368, 270171 },
      },
    },
    [257] = { -- Holy Priest
      src = "https://www.icy-veins.com/wow/holy-priest-pve-healing-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "One list, raid-focused. Ruby Whelp Shell is crit trained.",
      st = {
        S = { -- Soulcoiler Ritual Vessel
          270162 },
        A = { -- Gebbo's Bottomless Bag
          270164 },
        B = { -- Ruby Whelp Shell, Lightspire Core, Wavecaller's Seastone, Sigil of the Impending Eclipse, Hex Lord's Dooming Idol
          193757, 250214, 270167, 280835, 270169 },
        C = { -- Freightrunner's Flask, Vile Vial of Volatile Venom, Crucible of Erratic Energies, Mycolic Medicine, Locus-Walker's Ribbon, Glorious Crusader's Keepsake, Drum of Renewed Bonds
          250215, 273796, 264507, 250248, 249809, 251792, 248583 },
        D = { -- Stormbound Emblem of Dazar, Seed of Radiant Hope, Unstable Felheart Crystal
          273649, 250254, 250255 },
      },
    },
    [264] = { -- Restoration Shaman
      src = "https://www.icy-veins.com/wow/restoration-shaman-pve-healing-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "One list for raid and M+.",
      st = {
        S = { -- Twisted Horror's Tendril, Gebbo's Bottomless Bag, Soulcoiler Ritual Vessel, Wavecaller's Seastone, Hex Lord's Dooming Idol
          281215, 270164, 270162, 270167, 270169 },
        A = { -- Ruby Whelp Shell, Freightrunner's Flask, Drum of Renewed Bonds, Glorious Crusader's Keepsake
          193757, 250215, 248583, 251792 },
        B = { -- Lightspire Core, Vile Vial of Volatile Venom, Unstable Felheart Crystal, Seed of Radiant Hope
          250214, 273796, 250255, 250254 },
        C = { -- Mycolic Medicine, Stormbound Emblem of Dazar, Primal Philosopher's Stone, Gift of Light, Consecrated Chalice
          250248, 273649, 241291, 251788, 251789 },
      },
    },
    [270] = { -- Mistweaver Monk
      src = "https://www.icy-veins.com/wow/mistweaver-monk-pve-healing-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "One list for raid and M+.",
      st = {
        S = { -- Soulcoiler Ritual Vessel
          270162 },
        A = { -- Wavecaller's Seastone, Twisted Horror's Tendril, Sigil of the Impending Eclipse, Gebbo's Bottomless Bag, Hex Lord's Dooming Idol
          270167, 281215, 280835, 270164, 270169 },
        B = { -- Freightrunner's Flask, Stormbound Emblem of Dazar, Mycolic Medicine, Ruby Whelp Shell
          250215, 273649, 250248, 193757 },
        C = { -- Lightspire Core, Drum of Renewed Bonds, Glorious Crusader's Keepsake
          250214, 248583, 251792 },
      },
    },
    [1467] = { -- Devastation Evoker
      src = "https://www.icy-veins.com/wow/devastation-evoker-pve-dps-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "One list; page only has S, A, B.",
      st = {
        S = { -- Twisted Horror's Tendril, Font of Venomous Rage, Gebbo's Bottomless Bag, Wavecaller's Seastone
          281215, 270168, 270164, 270167 },
        A = { -- Freightrunner's Flask, Mindpiercer's Sigil, Vile Vial of Volatile Venom
          250215, 250224, 273796 },
        B = { -- Hex Lord's Dooming Idol, Knot of Writhing Serpents
          270169, 273794 },
      },
    },
    [1468] = { -- Preservation Evoker
      src = "https://www.icy-veins.com/wow/preservation-evoker-pve-healing-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "One list for raid and M+.",
      st = {
        S = { -- Soulcoiler Ritual Vessel, Gebbo's Bottomless Bag
          270162, 270164 },
        A = { -- Wavecaller's Seastone, Lightspire Core, Drum of Renewed Bonds, Ruby Whelp Shell, Freightrunner's Flask, Hex Lord's Dooming Idol
          270167, 250214, 248583, 193757, 250215, 270169 },
        B = { -- Gaze of the Alnseer, Light of the Cosmic Crescendo, Glorious Crusader's Keepsake, Effigy of Ula'tek's Faithful, Vile Vial of Volatile Venom
          249343, 249811, 251792, 274493, 273796 },
        C = { -- Mycolic Medicine, Unstable Felheart Crystal, Sporelord's Mycelial Insignia, Crucible of Erratic Energies
          250248, 250255, 268292, 264507 },
        D = { -- Seed of Radiant Hope, Preternatural Antivenom, Cosmic Bell
          250254, 270171, 264701 },
      },
    },
    [1473] = { -- Augmentation Evoker
      src = "https://www.icy-veins.com/wow/augmentation-evoker-pve-dps-gear-best-in-slot (12.1.7, 2026-11-30)",
      note = "Separate raid and M+ tables. Drum and Keepsake listed at Hero level.",
      st = {
        S = { -- Font of Venomous Rage, Twisted Horror's Tendril, Vaelgor's Final Stare
          270168, 281215, 249346 },
        A = { -- Hex Lord's Dooming Idol, Wavecaller's Seastone, Vexhul's Everflowing Gland, Lightspire Core, Fang of Umbral Malignance, Mindpiercer's Sigil, Freightrunner's Flask, Gebbo's Bottomless Bag
          270169, 270167, 270170, 250214, 270161, 250224, 250215, 270164 },
        B = { -- Sapling of the Dawnroot, Drum of Renewed Bonds, Knot of Writhing Serpents, Vile Vial of Volatile Venom, Ruby Whelp Shell
          250259, 248583, 273794, 273796, 193757 },
        C = { -- Glorious Crusader's Keepsake, Locus-Walker's Ribbon, Gaze of the Alnseer, Darkmoon Dominion: Hunt
          251792, 249809, 249343, 246304 },
        D = { -- Stormbound Emblem of Dazar, Ever-Collapsing Void Fissure, Darkmoon Dominion: Blood, Darkmoon Dominion: Rot, Darkmoon Dominion: Void
          273649, 251786, 246305, 246306, 246307 },
      },
      aoe = {
        S = { -- Fang of Umbral Malignance, Twisted Horror's Tendril
          270161, 281215 },
        A = { -- Font of Venomous Rage, Mindpiercer's Sigil, Wavecaller's Seastone, Gebbo's Bottomless Bag, Lightspire Core, Freightrunner's Flask, Vexhul's Everflowing Gland, Hex Lord's Dooming Idol
          270168, 250224, 270167, 270164, 250214, 250215, 270170, 270169 },
        B = { -- Drum of Renewed Bonds, Knot of Writhing Serpents, Vile Vial of Volatile Venom, Ruby Whelp Shell
          248583, 273794, 273796, 193757 },
        C = { -- Sapling of the Dawnroot, Glorious Crusader's Keepsake, Locus-Walker's Ribbon, Darkmoon Dominion: Hunt
          250259, 251792, 249809, 246304 },
        D = { -- Stormbound Emblem of Dazar, Ever-Collapsing Void Fissure, Darkmoon Dominion: Blood, Darkmoon Dominion: Rot, Darkmoon Dominion: Void
          273649, 251786, 246305, 246306, 246307 },
      },
    },
  },
}

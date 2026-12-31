-- Reading, saving and choosing stat orders.
local n = 0
local function ok(c, m) if not c then error("FAIL: " .. m, 2) end n = n + 1 end
local function near(a, b) return a and math.abs(a - b) < 1e-9 end
local char, spec, inval = "Ele-Realm", 262, 0
local ns = { GS = { db = {}, CharKey = function() return char end } }
ns.Sim = { CurrentSpecID = function() return spec end, Invalidate = function() inval = inval + 1 end }
local function load(f) assert(loadfile("../GearScout/" .. f .. ".lua"))("GearScout", ns) end
load("StatData"); load("StatOrders")
local O = ns.Orders
local function W(t, p) local P, e = O:Parse(t, p or "int"); ok(P, t .. " -> " .. tostring(e)); return P.w, P.tgt, P end
local function bad(t, pat, p) local P, e = O:Parse(t, p or "int"); ok(not P and e:find(pat), t .. " refused: " .. tostring(e)) end

-- orders
local w, tg, P = W("mastery > haste = crit > vers")
ok(near(w.mastery, .60) and near(w.haste, .52) and near(w.crit, .52) and near(w.vers, .45) and w.primary == 1, "simple order")
ok(not next(tg), "no target")
-- Sam's example: target above the main stat, then its later place
w, tg, P = W("1200 mastery > int > haste = crit > vers = mastery")
ok(tg.mastery.at == 1200 and near(tg.mastery.w, 1.10), "target above main stat")
ok(near(w.haste, .60) and near(w.crit, .60) and near(w.vers, .52) and near(w.mastery, .52), "after the target it matches vers")
ok(P.text == "Mastery to 1,200 > Int > Haste = Crit > Vers = Mastery", "read back: " .. P.text)
w, tg = W("mastery 1200 > crit > haste = vers")
ok(near(tg.mastery.w, .85) and near(w.crit, .60) and near(w.haste, .52) and near(w.mastery, .52), "target after main stat, then lowest")
w, tg = W("MASTERY to 1,200 rating > int > Critical Strike > h >= v")
ok(tg.mastery.at == 1200 and near(w.haste, .52) and near(w.vers, .45), "commas, words, aliases, >=")
w, tg = W("crit > haste 800 > mastery > haste > vers")
ok(near(w.crit, .60) and near(tg.haste.w, .52) and near(w.mastery, .45) and near(w.haste, .38), "a target in the middle keeps its place")
w, tg = W("haste 800 = mastery 1200 > crit > vers"); ok(tg.haste.at == 800 and tg.mastery.at == 1200, "two targets")
w, tg, P = W("mastery > haste"); ok(near(w.crit, .45) and near(w.vers, .45) and P.notes[1]:find("not listed"), "missing stats come last")
w = W("crit > int > haste > mastery > vers"); ok(near(w.crit, 1.1), "stat above the main stat")
w = W("haste ≥ crit > mastery > vers"); ok(w.haste > w.crit, "≥ sign")
-- exact weights
w, tg, P = W("mastery 0.6, haste 0.52, crit 0.5, vers 0.4"); ok(P.exact and near(w.mastery, .6) and near(w.vers, .4), "exact weights")
w = W("int=2 mastery=1.2 haste:1 crit 0.8 vers .5"); ok(near(w.mastery, .6) and near(w.vers, .25), "scaled to main stat = 1")
w, tg, P = W("mastery 0.6, haste 0.3"); ok(near(w.crit, .3) and #P.notes == 1, "missing weights = lowest")
-- ranks: a skipped number is a bigger drop, and a row can carry its own weight
w = W("int > mastery >> haste > crit > vers"); ok(near(w.mastery, .6) and near(w.haste, .45) and near(w.crit, .38), ">> skips a step")
w, tg, P = W("mastery 1200 > int > haste 0.7 = crit > vers"); ok(near(w.haste, .7) and near(w.crit, .6) and near(w.vers, .52), "one exact weight inside an order")
ok(P.text == "Mastery to 1,200 > Int > Haste 0.70 = Crit > Vers", P.text)
local function rt(t) local a = O:RowsText(O:Rows(t, "int"), "int"); local P1, P2 = O:Parse(t, "int"), O:Parse(a, "int")
  for _, s in ipairs({ "crit", "haste", "mastery", "vers" }) do
    ok(near(P1.w[s], P2.w[s]) and (P1.tgt[s] and P1.tgt[s].at) == (P2.tgt[s] and P2.tgt[s].at) and (P1.tgt[s] and P1.tgt[s].w) == (P2.tgt[s] and P2.tgt[s].w), t .. " survives the table: " .. a .. " / " .. s)
  end end
rt("mastery > haste = crit > vers"); rt("1200 mastery > int > haste = crit > vers = mastery"); rt("int > mastery >> haste > crit")
rt("mastery 0.6, haste 0.52, crit 0.52, vers 0.41"); rt("crit > haste 800 > mastery 0.35 > haste > vers"); rt("mastery 1200 > crit"); rt("mastery 0.6, haste 0.3")
local bt, be = O:RowsText({ { rank = 1, stat = "mastery", mode = "cap", amt = "" } }, "int"); ok(not bt and be:find("Type a cap for Mastery"), "empty cap explained")
bt, be = O:RowsText({ { rank = 1, stat = "mastery", mode = "weight", amt = "9" } }, "int"); ok(not bt and be:find("between 0 and 3"), "silly weight explained")
bt = O:RowsText({ { rank = 4, stat = "crit", mode = "none" }, { rank = 2, stat = "primary", mode = "none" } }, "agi"); ok(bt == "agi >> crit", "ranks sort and gaps count: " .. tostring(bt))
-- refusals, all with a sentence
bad("", "Type"); bad("mastery > speed", "speed"); bad("mastery 40% > haste", "rating"); bad("mastery > mastery", "twice")
bad("mastery > mastery 1200", "before its own"); bad("int 500 > crit", "main stat"); bad("agi > crit", "Intellect")
bad("mastery 5 > crit", "target"); bad("mastery > > crit > ", "empty"); bad("mastery = = crit", "empty"); bad("mastery 1200", "looks like a target")
bad("mastery 1200 > haste > mastery 1500", "two targets"); bad("int", "at least one"); bad(("x"):rep(300), "too long"); bad("hello there", "know")
ok(O:Parse("str > crit", "str") and O:Parse("main stat > crit", "agi"), "main stat words")

-- community default and hero talents
local r = O:Resolve(262, "st", "int"); ok(r and r.src == "community" and r.hero == "Farseer", "the recommended hero talent's order before one is seen")
local _, h0 = O:HeroFor(262, "st"); ok(h0 == "recommended" and O:Recommended(262, "aoe") == 56 and O:Recommended(259, "st") == nil, "recommended hero talents")
local hero, inst = 55, "none"
C_ClassTalents = { GetActiveHeroTalentSpec = function() return hero end, GetHeroTalentSpecsForClassSpec = function() return { 55, 56 }, 71 end }
GetInstanceInfo = function() return "Somewhere", inst end
ok(O:NoteHero() and not O:NoteHero(), "hero talent noted once")
r = O:Resolve(262, "st", "int"); ok(r.hero == "Stormbringer" and r.P.w.crit > r.P.w.haste, "Stormbringer order")
hero, inst = 56, "party"; O:NoteHero()
r = O:Resolve(262, "aoe", "int"); ok(r.hero == "Farseer" and r.P.w.haste > r.P.w.crit, "Farseer in dungeons")
hero, inst = 55, "raid"; O:NoteHero(); inst = "none"
ok(O:Resolve(262, "st", "int").hero == "Stormbringer" and O:Resolve(262, "aoe", "int").hero == "Farseer", "raid and dungeon builds remembered apart")
O:SetHero(262, "aoe", 55); ok(O:HeroFor(262, "aoe") == 55, "hero chosen by hand")
O:SetHero(262, "aoe", nil); ok(#O:HeroList(262) == 2, "two hero talents to pick from"); local _, how = O:HeroFor(262, "aoe"); ok(how == "seen here", "back to automatic")
ok(O:Resolve(262, "st", "int", "hero:Farseer").hero == "Farseer", "hero variant")
ok(O:Resolve(99999, "st", "int") == nil, "unknown spec falls through")

-- saving: per character, shared, and across characters and specs
ok(O:Save(262, "st", "haste > crit > mastery > vers", "char", "int"), "save for this character")
r = O:Resolve(262, "st", "int"); ok(r.src == "char" and near(r.P.w.haste, .6), "own order used")
ok(O:Resolve(262, "aoe", "int").src == "community" and O:Resolve(264, "st", "int").src == "community", "only that spec and content")
char = "Alt-Realm"; ok(O:Resolve(262, "st", "int").src == "community", "another character isn't affected")
ok(O:Save(262, "st", "crit > haste > mastery > vers", "shared", "int"), "save for all")
ok(O:Resolve(262, "st", "int").src == "shared", "alt uses the shared order")
char = "Third-Realm"; ok(O:Resolve(262, "st", "int").src == "shared", "so does a new character")
char = "Ele-Realm"; ok(O:Resolve(262, "st", "int").src == "char", "own order beats shared")
ok(O:Reset(262, "st") == "char" and O:Resolve(262, "st", "int").src == "shared", "reset: own first")
ok(O:Reset(262, "st") == "shared" and O:Resolve(262, "st", "int").src == "community", "then shared, then community")
ok(O:Reset(262, "st") == nil, "nothing left")
local P2, e2 = O:Save(262, "st", "nonsense", "char", "int"); ok(not P2 and e2 and O:Resolve(262, "st", "int").src == "community", "bad text is never saved")
O:Save(262, "st", "haste > crit", "char", "int"); O:Save(262, "st", "vers > crit", "shared", "int")
ok(O:Resolve(262, "st", "int").src == "shared", "saving for all replaces this character's older order"); O:Reset(262, "st")
ok(O:Resolve(262, "st", "int", "base").src == "community", "base variant ignores own orders")

-- switched off, kept
O:Save(262, "st", "vers > crit", "char", "int"); O:SetOff(262, "st", true)
ok(O:Resolve(262, "st", "int").src == "community" and O:Saved(262, "st"), "switched off but not lost")
O:SetOff(262, "st", false); ok(O:Resolve(262, "st", "int").src == "char", "back on"); O:Reset(262, "st")

-- my builds
O:Track(262, "st", true); O:Track(262, "aoe", true); O:Track(264, "st", true)
local l = O:Tracked(); ok(#l == 3 and l[1].main and l[1].key == "262:st" and O:Main() == "262:st", "first ticked build is main")
O:SetMain(264, "st"); ok(O:Tracked()[1].key == "264:st", "main can change")
O:Track(264, "st", false); ok(O:Main() == nil and #O:Tracked() == 2, "unticking the main build clears it")
char = "Alt-Realm"; ok(#O:Tracked() == 0, "builds are per character")
local t, s = O:Status(262, "st", "int"); ok(t:find("Mastery") and s:find("Community order") and s:find("Method"), "status: " .. t .. " / " .. s)
ok(inval > 5, "changes refresh the sim")
print("all passed (" .. n .. ")")

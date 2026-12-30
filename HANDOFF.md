# N.Y.A.T (Not Your Average Tycoon) — Development Handoff

- **Version:** 0.85 (characters a third bigger, to scale with furniture; character creator)
- **Last Updated:** December 30, 2026 (documentation only; last gameplay change December 21)
- **Team:** Tariq, lead designer (final approval). Astra, project organizer (priorities, briefs, decisions). Claude, lead developer (code, art pipeline, testing).
- **Target Platform:** Cross-platform 2.5D top-down pixel art (iOS/Android phones, iPad/tablets, Desktop/Steam)
- **Repo:** github.com/kinglyarab/nyat — playable web build at kinglyarab.github.io/NYAT
- **Workflow:** Claude builds in Godot 4.3 (GDScript); every push to `main` auto-exports a web build to GitHub Pages; the owner plays it on iPad.

> **Maintenance rule:** This file is the single source of truth. Update it on every change: version number, the Elevator Pitch (if features change), the Decision Log, the Build Status section and the Changelog.

---


> **Dec 30, 2026, PixelLab stage 1 (waiting for Tariq's verdict):** the approved adventurer now has 12-frame walk loops, front and back, made from the original concept art. See `docs/concepts/pixellab/README.md`. Not in the game yet. Clothes are not separate yet; that is stage 2 and needs PixelLab's paid plan.

## 0. Build Status (what actually exists in the repo right now)

> **Art status (owner decision, Dec 21, 2026): the current build is a ROUGH DRAFT.** Every sprite, texture and lighting setup in the repo is a placeholder that proves layout and mechanics only. The target look is the owner's concept renders in `docs/references/` and the Meshy concept renders in `docs/concepts/`.
>
> **No chibi avatars. Ever.** Characters have humanoid proportions, **locked at 3.5 heads tall** (see section 4B). The v0.70 chibi placeholders were removed in v0.83; the avatar, clients, Intern and merchant all use the approved body now.

> **v0.84 (Dec 21, 2026): character creator.** All 114 flow checks pass (as of v0.85); not yet play-tested by the owner. New players start in it; later it is the **Wardrobe** button (V key, controller L3; on the shop floor Build takes the button's place, so use the key or go home). Male and female bodies, 8 + 8 haircuts (all usable on both), 4 hats, 4 tops, 4 bottoms, 4 shoes, plus gloves, wrists, 2 glasses, backpack and wings, all recolourable. Turn, walk preview, Surprise me. Everything is free for now: which items cost Coins, Crowns or drops is undecided. How it works and how to add items: `docs/CHARACTER_CREATOR.md`.

> **v0.80 (Dec 21, 2026): UI, fishing and tycoon loop.** Not yet play-tested by the owner; every new number is a placeholder in `data/economy.json`.
>
> **UI ("cosy workshop").** One shared style in `scripts/ui_draw.gd`: walnut panels with a stitched gold line and rounded pixel corners, parchment buttons with a pressable lip, parchment cards for good news, key-cap prompts, toast pills, a hanging-sign banner. Rounded Fredoka font (`assets/fonts/`, SIL OFL). Research takeaways used: cosy UI is warm, soft-cornered, low-contrast and consistent; show only what is needed; abundance and low stakes over pressure.
>
> **Fishing ("Flow").** Same rhythm bar the owner liked, rebuilt for volume. Every hit lands fish (Good 1, Perfect 2). A streak builds **Flow x2 / x3 / x4 (Frenzy)** at 8 / 20 / 40, multiplying fish per hit. A miss only drops Flow one step. **Shooting-star notes** every 10-16 beats give a Starfall of +8 fish (times Flow). New Collection Log entries drop in as a card **without stopping the rhythm**. Notes are little fish swimming to a lure ring. Bites come in 0.5-1.1 s. Expected haul is roughly 150-500 fish a minute depending on skill (was ~30), so a 1-in-5,000 fish is minutes, not hours. Sell values were cut (common 2 -> 1, uncommon 15 -> 6, rare 60 -> 30, ultra 250 -> 150, exotic 600 -> 500) to keep Coins per minute level with the business. The bag saves as counts and sells in one pass.
>
> **Tycoon loop (the business ladder).** Borrowed from tycoon research: visible cause and effect, short interlocking goals, a new toy each time a layer is mastered, setbacks as problems not failures, star ratings, and idle-game "managers".
> - **Stars (0-5):** each star has 3 goals shown as a to-do card on the floor. Finishing them pays Coins and unlocks the next toy. Star 1 Open for Business -> Rush Hour. Star 2 Local Favourite -> Imp Intern. Star 3 Well-Oiled Chaos -> VIP clients. Star 4 Talk of the Nexus -> second Intern. Star 5 Not Your Average Tycoon -> Legend (Prestige hook, not built).
> - **Rush Hour** (button or R / RB): 60 s of clients arriving ~3x faster, fees x1.5, a combo (+5% per client served in a row, broken by a walk-out), then a graded result card (S/A/B/C) with a bonus and Hype. 2 min cooldown.
> - **Imp Intern** (600, then 2,400 Coins): walks to jammed stations and fixes them, and empties stations whose storage is 60% full.
> - Moment-to-moment loop: clients in -> serve -> Coins -> upgrade/buy/place -> more Hype -> more clients; ring the bell for a burst; hire help so the floor runs while you fish.

> **v0.70 visual overhaul (Dec 21, 2026).** Every sprite, room and backdrop was repainted by a new art generator to match the owner's concept renders (4 new ones in `docs/references/`): placeholder characters (wrongly chibi, to be replaced; ~2.3 heads, 48x64, idle x2 / walk x6 / sit), half-timbered lantern-lit rooms, cobbled twilight Nexus with houses, stone-arch portals, animated cosmic water (shader), halos, flicker, drifting motes and a dusk vignette. The game now renders at **640x360 with whole-number window scaling and camera zoom 1.0** (crisp pixels; the view is ~12% closer than the old 0.7 zoom). The Chaos Management Agency was re-themed from sci-fi to cozy arcane office; mechanics are unchanged. Movement: distance-driven 6-frame walk, start hop, dust puffs, idle breathing, softer camera. **Read `docs/ART_BIBLE.md`** for the look rules, research and how the art is made. All 82 flow checks pass. Not yet done: owner play-test of the new feel on iPad; UI panels still use the old style.

**Current milestone: Phase 1b (first station + economy).** The Walk & Fish Slice is done (owner tested on iPad: fishing feels good, full T1 log completed).

**World map:** Tycoon Floor ⇄ Sanctuary ⇄ Social Nexus ⇄ Tier 1 pond / Tier 2 pond. The sanctuary has two portals: violet to the Nexus, amber to your Tycoon Floor. The sanctuary's portal and every pond's return portal lead to the Nexus. Tier 2 (Crystal Grotto) unlocks at 9 Collection Log entries (a full Tier 1 log). Tier 3 (Celestial Cloud Sea) unlocks at 18 entries, but its pond isn't built yet.

| System | Status | Where |
|---|---|---|
| Godot project + Pages auto-deploy | Done | `project.godot`, `.github/workflows/web.yml`, `export_presets.cfg` |
| Adaptive input (touch / keyboard / controller, last device wins) | Done | `scripts/input_manager.gd`, `scripts/touch_controls.gd` |
| Isometric engine (grid-space movement + collision, y-sort by footprint centre) | Done | `scripts/world_base.gd` |
| Sanctuary room (isometric, brick/panel walls, porthole, neon sign, pendant lamps) | Done (placeholder art) | `scripts/sanctuary.gd` |
| Avatar (4 diagonal facings, walk cycle, sit, single outfit layer) | Done (placeholder art) | `scripts/player.gd` |
| Pond portal → Tier 1 pond (Sunlit Park Pond, floating island, 2 piers) | Done | `scripts/pond.gd` |
| Placeholder art generator (Python, bakes PNGs + anchors) | Done | `tools/art/gen_art.py` → `assets/art/` |
| Rhythm fishing (note bar, continuous beat, fish every 3 hits, preview boxes, new-entry card) | Done | `scripts/fishing.gd`, `scripts/fishing_ui.gd`, `scripts/hud.gd` |
| Flex chairs: sit anywhere (X), 3 chairs, chair picker | Done | `scripts/flex_chair.gd`, `scripts/chair_menu_ui.gd`, `data/chairs.json` |
| Synthesized placeholder sounds (beat, hits, catch, new entry, sit) | Done | `scripts/sfx.gd` |
| Social Nexus hub (portals home + Tier 1/2/3, fountain, Sell & Salvage stand) | Done (T3 pond not built) | `scripts/nexus.gd` |
| Tier 2 pond: Crystal Grotto (crystal cave, 12 entries incl. 4 Exotics, 1-in-5,000 ceiling, two stone walkways) | Done | `scripts/grotto.gd`, `data/fishing_drops.json` |
| Rhythm patterns per pond: double notes + hold notes | Done (Grotto only; T1 stays all taps) | `scripts/fishing.gd`, `scripts/fishing_ui.gd` |
| Collection Log tabs per pond | Done | `scripts/collection_log_ui.gd` |
| Sell & Salvage stand (Coins / capped Crowns) | Done | `scripts/market_ui.gd`, `data/economy.json` |
| **Tycoon Floor** (separate business area reached from the sanctuary's amber portal) | Done | `scripts/tycoon.gd` |
| Archetype pick on first visit (Chaos Management Agency built; 4 others "coming soon") | Done | `scripts/archetype_ui.gd` |
| Agency stations: Intake Desk, Quantum Synthesizer, Slime Containment Vat, Containment Pylon | Done | `data/economy.json`, `scripts/station.gd` |
| Living business: clients walk in, check in, queue, get served, pay, leave; patience + walk-outs; Hype drives arrivals | Done | `scripts/tycoon.gd`, `scripts/client.gd` |
| Build mode: buy / place / move stations on a free grid, synergy preview, path-safe placement, floor expansions | Done | `scripts/build_ui.gd` |
| Station-specific jams (sparks / slime puddle / paperwork), milestone upgrades at Lv 5 and 10, adjacency synergies | Done | `scripts/game_state.gd`, `scripts/station.gd`, `scripts/station_ui.gd` |
| Collection Log (per-pond tab, T1 only) | Done | `scripts/collection_log_ui.gd` |
| Tackle Bag (temporary catch storage) | Done (basic) | `scripts/game_state.gd` |
| Save / load (versioned JSON) | Done | `scripts/save_system.gd` |
| Data-driven fish table | Done | `data/fishing_drops.json` |
| Stations, gardens, archetypes, prestige, trading, gacha, audio | Not started | — |

**Art status:** the slice is isometric, matching the concept renders' angle. Rooms, props and the avatar are placeholder PNGs baked by `tools/art/gen_art.py` (with anchors in `assets/art/meta.json`); fish icons, the bobber and light textures are still drawn at runtime in `scripts/pixel_art.gd`. The placeholder art is well below the detail target in Section 4A and will be replaced file by file.

**Controls in the slice:**
- Station: walk up and press ACTION. Jammed = instant 1-tap fix; otherwise the panel opens and collects its Coins. Stand: walk up to the counter in the Nexus.
- Build mode (Tycoon Floor only): **B** / controller **LB** / the **Build** button. Touch: tap a shop card, tap the floor to position, tap **Place**; tap a placed station to pick it up and move it. Keyboard/controller: **1–4** pick a shop item, arrows move the cursor, Space/A picks up or places, Esc/B cancels or leaves.
- Touch: left thumb = floating joystick; bottom-right = big **ACTION** button (interact / cast); **SIT** button left of it; top-right = **Collection Log** and **Chairs** buttons. While fishing, tap anywhere to hit a note (the small X stops fishing).
- Movement is screen-relative, and **diagonal input follows the floor grid** (v0.56): up+right walks straight along a grid axis, the way piers, walls and rugs run; pure up/down/left/right move straight on screen. Constant 100 px/s on screen. Acceleration is near-instant and stopping is immediate (no ice-skating). The avatar always faces one of the four diagonals.
- **Camera:** zoom 1.0 at 640x360 with whole-number scaling since v0.70 (was 0.7 in v0.56). About 12% closer than the zoom the owner approved; see the open question in section 5.
- Keyboard: Arrows or WASD move; **Space** (or Enter/E) = action / hit note; **X** = sit / stand; **C** = Chairs; **L** (or Tab) = Collection Log; **Esc** = close / stop fishing.
- Controller: Left stick / D-pad move; **A** = action / hit note; **X** = sit / stand; **Select** = Chairs; **Y** = Collection Log; **B** = close / stop fishing.

---

## Elevator Pitch & Quick Summary (Living Overview)

**10-second pitch:** A cozy, high-detail 2.5D top-down pixel-art tycoon with warm dynamic lighting, set in a Habbo Hotel-style creative sandbox. Players choose an establishment **Tycoon Archetype** (Cozy Storefront/Cafe, Nightclub/Arcade Lounge, Cosmic Casino & Resort, Chaos Management Agency, or Botanical Conservatory), run grounded tycoon stations (Coins), build with hundreds of decor pieces and interactive playable furniture (arcade cabinets, slots, roulette, table games, multi-seat Connect 4, Billiards, 4+ player Mini Poker using Coins/table chips — never Crowns — and the 2nd-rarest-tier **Cosmic Fishing Rift** for private sanctuary fishing). They earn Visitor Hype and "house" Coins from guests playing in their Casino, buy exotic seeds from visiting cosmic traders to tend tiered-growth botanical gardens (up to 1-week Exotics and 1-month Mythics), grind RNG **Cosmic Fishing** across tier-scaled rotating themes (T1 weekly up to 1-in-500, T2 biweekly up to 1-in-5,000, T3 monthly up to 1-in-50,000, Cosmic pulls 1-in-100,000 with global announcements; tiers unlocked by Collection Log entries, thresholds TBD), open or trade Mystery Chests / Cosmic Giftboxes, spin Gacha Machines (Crowns Gacha + two rotating Premium Capsules at $1 and $2; the #1 Cosmic tier is never buyable), mix-and-match 5 cosmetic slots, and trade with friends live in the Social Nexus or via an automated Trade Plaza Booth Plot — with no fake idle-game octillion-dollar inflation, and an economy built to keep trading feeling valuable.

**Vibe mashup:** The room-building sandbox, playable furniture and social lounge of Habbo Hotel + the Collection Log dopamine and RNG hunting of Old School RuneScape + the hangout plazas, flex chairs and outfits of MapleStory, wrapped around a cozy 2.5D top-down pixel-art sanctuary with warm dynamic lighting.

### Core Pillars at a Glance
- **Choose your archetype & build your sanctuary:** pick an archetype in a Habbo-style sandbox with hundreds of decor items and playable furniture (Coins or non-tradeable table chips only — never Crowns). Earn grounded "house edge" Coins (rates TBD), Visitor Hype, walk your avatar around the estate running stations, toggling Overdrive, doing 1-tap fixes, arranging synergies, tending gardens, displaying trophies, prestiging ("Pivot & Rebrand") while keeping all decor and grown plants, hosting visitors, and reading the "Sanctuary Gazette" login recap.
- **Unlock pond tiers via Collection Log & fish rotating themes:** see Section 2.
- **The three-way drop choice:** every rare drop stamps the Collection Log permanently; then sell for Coins, display for prestige, or trade (including sealed Mystery Chests / Cosmic Giftboxes for Crowns).
- **Flex & trade in the Plaza:** Coins can't buy the player market. Players trade catches, seeds, grown plants, furniture, pets, sit chairs, outfit pieces, premium capsule items and unbuyable Cosmic pulls for Crowns — live (items + Crowns, 3-second anti-scam countdown) or through automated booth plots.

---

## 1. High-Level Concept & Hook
- **5-slot modular cosmetics & F2P gacha economy:** Head, Torso, Legs, Feet, Back. Monetization through tradeable cosmetic Gacha Capsules that feed the Trade Plaza.
- **Walkable avatar tycoon:** the player controls a physical avatar walking around their space (virtual joystick / tap-to-move on mobile), managing automated stations while gathering, decorating and showcasing rares.
- **Habbo-style creative sandbox & selectable archetypes:** 5 archetypes, switchable on prestige; big furniture catalog, wall/floor customization, playable furniture so visitors actually hang out.

## 2. Core Gameplay Loop & Mechanics

### Day-to-day loop
0. **Onboarding (first 5 minutes):** body type (Male/Female), skin, hair colour/style, 1 of 5 starter outfits; pick 1 of 5 archetypes (rebrand possible on prestige); starter room with 1 station, 1 garden plot, free Rickety Wooden Chair; 30-second Tier 1 fishing tutorial.
1. **Estate & station management:** collect Coins, toggle Overdrive, 1-tap fixes, grid synergies, pop-up dilemmas, property upgrades, Sanctuary Gazette.
2. **Sanctuary curation:** buy exotic seeds from visiting traders, tend/cross-breed plots, keep grown plants as decor or trade them.
3. **Social Nexus & gathering runs:** portals to Clog-unlocked fishing ponds, visit friends, sit in flex chairs, spin gacha.
4. **Trade Plaza & salvage:** salvage unwanted drops for Crowns at the Salvage NPC (daily-capped), or trade/barter in the Plaza.

### Portals & tier-scaled pond themes
- **Social Nexus:** shared public plaza with the Trade Plaza, Fishing Pond Portals and Seasonal Event Portals.
- **Clog gating:** higher tiers unlock at Collection Log entry milestones (thresholds TBD). Keeps the player base concentrated in 3 core hubs. Themes rotate on staggered schedules within each tier's visual bracket; per-pond logs are permanent, so no permanent FOMO.
- **Tier 1 (Basic fish, ceiling 1-in-500, weekly):** from the start. Simple grounded themes — Sunlit Park Pond, Neighborhood Fishing Pier, Quiet Forest Stream.
- **Tier 2 (Basic + Exotic, ceiling 1-in-5,000, biweekly):** Clog milestone (9 entries). Stylized themes — Crystal Grotto, Lantern-Lit Midnight Canal, Sunken Rooftop Pool.
  - **In the build (v0.54): Crystal Grotto.** A glowing crystal cave with rock walls and crystal veins, a luminous pool with caustics, two stone walkways, crystal clusters, glow mushrooms, stalagmites and crystal lamps. Fish: Crystal Minnow, Glowfin Tetra, Slate Carp, Blind Cavefish (commons); Prism Perch 1/30, Lantern Eel 1/60 (uncommon); Amethyst Angelfish 1/200, Geode Crab 1/350, Crystal Geode Chest 1/600 (rare, container); Mirror Koi 1/800, Aurora Betta 1/1500, **Prismatic Arowana 1/5000** (Exotic). New rarity **Exotic** (pink).
- **Tier 3 (Basic, Exotic, Legendary, Cosmic; ceiling 1-in-50,000, Cosmic 1-in-100,000; monthly):** higher Clog milestone. Spectacle themes — Celestial Cloud Sea, floating island over a nebula pond, Volcanic Caldera Rim with themed fish variants.
- **Broadcasts:** Cosmic pulls trigger a global announcement (player name, pull name, odds). Rare/Exotic/Legendary pulls can show instance notifications in shared hubs.
- **Anti-boredom:** surge days (Solar Flare Surge, Astral Eclipse, Meteor Shower) and "Cosmic Frenzy" hotspots.
- **Seasonal 4th portal:** holidays (Halloween, Winter, Lunar New Year…) with event fishing, a holiday seed trader, temporary event currency (Spooky Candy, Frostflakes) for tradeable items, and recurring event logs.

### Cosmic Fishing mechanic
- **Design goal:** relaxed, chat-friendly grinding; a missed timing check never loses a rare.
- **Rhythm game (v0.52, replaces the 3-pulse button):** cast, wait a moment for a bite, then notes slide right-to-left along a bar at the bottom of the screen toward a hit zone, one note per beat with a beat sound. Hit each note as it reaches the zone (tap anywhere / Space / A). Judgements: Perfect (±0.06s), Good (±0.15s), Miss; a tap up to 0.32s early counts as an "Early" miss, taps far from any note are ignored.
- **Note patterns (v0.54):** each pond sets `rhythm.doubles` and `rhythm.holds` in `data/fishing_drops.json` (chance per beat). **Double notes** (orange) are two taps half a beat apart, each counting as a hit. **Hold notes** (teal bar) must be pressed on the beat and held until the tail; letting go early is a miss ("Let go!"); a completed hold counts as one hit. Sunlit Park Pond: all single taps. Crystal Grotto: 14% doubles, 12% holds. Holding works with a finger anywhere on screen, Space, or controller A.
- **Continuous pulling (v0.52, replaced by Flow in v0.80, see section 0):** every **3 hits in a row** pulls one fish, and the beat keeps going, so a player in rhythm keeps pulling fish every 3 beats. A miss only resets the count toward the next fish. After 8 missed notes in a row the fish drift off and the line reels in. Each cast picks a tempo: slow 0.84s, medium 0.66s, fast 0.52s per beat.
- **Catch feedback:** a regular catch shows a small preview box (icon, name, rarity, odds) top-left that fades after ~3s, plus a fish leaping from the bobber to the player. Only a **brand-new Collection Log entry** pauses the beat and shows the full catch card; tapping resumes the beat after a 2-beat count-in.
- **Haptics are a bonus layer, not required:** synced vibration on native mobile builds for eyes-free play. The game must be fully playable from visuals + audio alone (Safari web builds have no vibration).
- **Auto-Fish:** slower AFK mode with a daily time budget (TBD) that resets daily on server time.

### Three-way drop dilemma, storage & collectibles
- **Permanent Clog stamp** on acquisition of any rare catch, mutated plant or artifact.
- **Sell vs. display vs. trade:** sell for Coins, display for prestige/foot traffic, or trade / salvage for Crowns.
- **Storage split:** unlimited Main Storage Vault (cosmetics, chairs, pets, furniture, seeds, display specimens) + Temporary Catch Storage (Tackle Bag/Cooler, Coins-upgradeable, capacity TBD) for fresh catches during runs.
- **Tradeable container catches:** Mystery Sunken Chests / Cosmic Giftboxes — open for pond-specific furniture/cosmetic rolls, or trade sealed.
- **Botanical gardens:** expand plots via Coins; rotating trader seeds from fast starters to 7-day Exotics and 28–30-day Mythics; daily tending (water, weed, clear spores) shaves flat time (TBD) and never kills neglected plants. Seeds and grown plants are tradeable.
- **5-slot cosmetics, pets & flex chairs:** proportionate 2.5D sprites (no chibi), optional light thematic buffs (TBD), Rare+ follower pets with VFX (e.g. Baby Cerberus fire footprints), MapleStory-style "Sit" anywhere: press **X** (touch **SIT**) to sit in the equipped flex chair wherever you stand; moving or X again stands up.
- **Flex chairs in the build (v0.52, test set, all owned):** **Rickety Wooden Chair** (Common, free starter), **Royal Crown Throne** (Rare: gold frame, red tufted velvet, crown crest with gems, dais), **Crescent Dream Swing** (Ultra-Rare with effects: a sleepy crescent moon in a nightcap floats overhead, a rope swing hangs from it and gently sways the sitter, a nebula cloud drifts underneath, plus sparkles, three orbiting stars, a soft violet glow and occasional shooting stars). Chair picker via the **Chairs** button / C. Chair data lives in `data/chairs.json`; chairs face the camera (SE or SW).

### Sanctuary chaos, prestige & offline recap
- **Station chaos (implemented v0.53, moved to the Tycoon Floor v0.60):** chaos and Overdrive only run while the player is on the Tycoon Floor (and not in build mode); away (Nexus, ponds, offline) stations earn at Chill rate with no chaos. A full chaos meter jams the station (earns nothing, sparks/smoke/red light/alarm bubble) until the 1-tap fix. No destruction or theft.
- **Station chaos (design):** offline-safe (pauses offline and in the Nexus), no destruction or theft. Chill Mode (100% baseline, no upkeep) vs. Overdrive (bonus % and chaos cadence TBD); walk-up 1-tap fixes give bonus Coins + "Smooth Sailing"; adjacency synergies + patrolling Quirk-Technician NPCs.
- **Dynamic events & special visitors:** temporary boosts and Hype surges; never inject Crowns.
- **Prestige ("Pivot & Rebrand"):** resets stations, garden plot slots/levels and unspent Coins; grants permanent Meta-Perks; keep or change archetype. Preserves decor, furniture, trophies, grown plants, seeds, Crowns, cosmetics, chairs, pets and Clogs. Hard-blocks if unharvested grown plants remain; warns if seeds are mid-growth.
- **Sanctuary Gazette:** login recap of offline Coins with quirky headlines, friend co-op maintenance & outfit buffs, garden readiness, booth sales and trader alerts.

### Interactive furniture, social visiting & trading
- **Playable furniture, Coins-only stakes:** arcade cabinets (local high scores), slots, roulette, Chess (match-history plaque), Connect 4, Billiards, 4+ player Mini Poker. Coins or non-tradeable chips only. Casino owners earn house-edge Coins; hosts gain Room Hype (caps/edge TBD).
- **Cosmic Fishing Rift:** placeable portal; host and visitors fish privately, each from their own highest unlocked tier's active theme, plus 4 Rift-exclusive Clog catches (TBD).
- **Quick-inspect, Navigator & co-op:** tap an avatar to Add Friend / Visit (privacy: Open-to-Strangers vs. Friends-Only) / Invite to Trade. Navigator tabs: Featured/Top Hype, Cosmic Rift Open, Arcade & Casino Lounges, Friends & Mutuals; custom room titles + up to 2 tags. Strangers are view-only but can play furniture and use a Rift; mutual friends can water plants, do 1-tap fixes and share outfit buffs.
- **Live trade window & booth plots:** dual-pane (items + Crowns), dual Ready lock-in that resets on any change, 3-second countdown before Accept. Booth plots post automated Crowns / barter / WTB offers with the avatar seated in their flex chair.

## 3. Game Rules & Economy Design

**Guiding principle (owner priority):** a *healthy-feeling* economy comes first, because it is what makes social trading satisfying. Rare items should keep their value; Crowns should feel earned. Every economy change is judged against this.

- **Grounded, non-exponential economy:** no billions/trillions. Exact yields, costs, payouts and stake ranges are TBD for a balance pass. Coins are non-tradeable and can never buy into the trade economy.
- **Active-play rewards:** modest passive baseline + RNG windfalls from active play. Clog progression unlocks higher tiers.
- **Currency split:**
  - **Coins:** non-tradeable tycoon currency (stations, gardens, Coins-only games).
  - **Crowns:** the player-trade currency.
    - **Single faucet:** Crowns are created *only* by the Salvage NPC. They can never be bought with real money and never come from events, visitors or stations.
    - **Indirect real money is fine:** a player may buy a premium capsule and sell the item for Crowns; this moves existing Crowns, it never creates new ones.
    - **Salvage pays well below market value** so trading with players is always the better deal.
    - **Daily salvage limit** (amount TBD, resets on server time): stops bot/Auto-Fish farming of the only faucet and rewards daily check-ins.
  - **Crown sinks (remove Crowns from the game to prevent long-term price inflation):**
    - **2% trade tax** on Crowns in completed trades (tunable).
    - **Crowns Gacha** spins.
    - **Booth Plot rental fee** in Crowns (proposed; tunable).
- **Real-money monetization integrity:** IAP never sells Coins or Crowns and never boosts Cosmic odds (Cosmic tier is gameplay-RNG-only, equal odds). Two pure-RNG Premium Capsules ($1 weekly rotation, $2 biweekly; 5 sets × 5 slots = 25 items each; no pity / duplicate knockout) plus optional Booth Plot convenience. Manual trading stays free.
- **Implemented placeholders (v0.53, all in `data/economy.json`, all TBD for the balance pass):**
  - (Sell values below were cut in v0.80; `data/economy.json` is current.) Sell for Coins by rarity: Common 2, Uncommon 15, Rare 60, Ultra-Rare 250, Exotic 600 (Mystery Sunken Chest 40, Crystal Geode Chest 150, Prismatic Arowana 3000).
  - Salvage for Crowns by rarity: Common 0 (can't be salvaged), Uncommon 1, Rare 4, Ultra-Rare 15, Exotic 20 (chests 3 / 8, Prismatic Arowana 40). **Daily salvage cap: 100 Crowns per UTC day** (raised from 40 in v0.55). Salvage stops before an item would go over the cap.
  - Shared station rules: +50% base per level, max Lv 10, upgrade cost 60 × level², storage = 30 min of passive output, Overdrive = +60% passive and 1.5× faster jobs but builds chaos, fix bonus = 3 min of output, Smooth Sailing +25% fees/passive for 2 min, offline Chill earnings capped at 8 h (and by storage).
  - **Intake Desk** (intake): 3 Coins per check-in, 2.4s per client, 4 Coins/min passive, first one free, second 600; jam: Paperwork Avalanche. Lv 5 Fast Track (check-ins twice as fast), Lv 10 VIP Desk (15% of clients are VIPs who pay 3× at their job).
  - **Quantum Synthesizer** (service, blue jobs): 14 Coins per client, 4.5s, 12 Coins/min passive, 600 / 1200 / 1800; jam: Phase Desync. Lv 5 Twin Chambers (serves 2 at once), Lv 10 Self-Stabilizing (jams clear after 45s).
  - **Slime Containment Vat** (service, green jobs): 22 Coins per client, 6.5s, 9 Coins/min passive, 450 / 900 / 1350; jam: Slime Overflow. Lv 5 Deep Vat (double storage), Lv 10 Slime Siphon (+50% fees).
  - **Containment Pylon** (support): 250 / 500 / …, max 4, no clients; neighbouring stations build chaos 40% slower (Containment Field).
  - **Synergy:** Quantum Synthesizer next to a Slime Vat = **Coolant Loop** (+15% client fees on both). "Next to" = footprints within 0.6 tiles.
  - **Clients & Hype:** Hype 0–100 (starts 20): +3 per finished job, −6 per walk-out. Arrivals every 13s at 0 Hype down to 4s at 100. Max clients on the floor 4 / 6 / 8 by floor size. Patience 45s per stage (drains 1.5× at a jammed station).
  - **Floor expansions:** 10×8 (start) → 14×10 for 1,500 → 18×12 for 6,000.
  - **Rates to watch:** active fishing (~2 Coins per common every ~2s) out-earns a Lv 1 station roughly 5×. That matches "modest passive baseline, active play rewarded", but check it in the balance pass.
- **Anti-RMT (planned):** trade restrictions on brand-new accounts (exact rules TBD).
- **Non-linear upgrades:** every 5th/10th station upgrade changes behaviour/synergies. Offline Chill Mode cap (hours TBD).
- **Server time:** every timed system (pond rotations, plant growth, daily Auto-Fish budget, daily salvage limit, capsule rotations) runs on server UTC time in the live game. Phase 1 single-player uses the device clock as a stand-in behind one time function (`GameState.now_unix()`) so swapping in server time is a one-place change.
- **Legal check before Phase 3:** paid capsules and casino-style furniture affect store age ratings and are restricted in some regions (e.g. Belgium treats paid loot boxes as gambling). Review before live monetization.

## 4. Technical Guidelines, Repository Layout & Roadmap

- **Engine:** Godot 4.3, GDScript, GL Compatibility renderer (required for web).
- **Projection: isometric 2:1 (decided v0.51)**, same angle as the concept renders. One tile = a **64×32 diamond** (the isometric form of the approved 32×32 tile). `screen = ((gx − gy)·32, (gx + gy)·16 − z)`. Nearest-neighbour filtering, pixel snapping on.
- **Grid space is the truth:** positions, collision, interactables and fishing targets are all in grid units; screen positions are derived. Rooms float in a void (space for sanctuaries, sky for ponds) drawn on a background layer.
- **Depth sorting:** every prop node sits at its footprint **centre** (y-sort compares that); its texture is offset so the art's anchor lands on the footprint's front corner. Hanging things (pendant lamps) live on an `overhead` layer above everyone.
- **Facings:** 4 diagonals (SE, SW, NE, NW). Two views are drawn ("front" = SE, "back" = NE) and mirrored for SW/NW. Furniture follows the same rule later (2 drawn rotations, 2 mirrored).
- **Avatar:** humanoid proportions locked at 3.5 heads, 104 px master (section 4B; never chibi or super-deformed) so 5 cosmetic layers + chairs read clearly. The sprites in the repo (128×144 canvas, feet at (64, 136), shown at half size) follow it since v0.83.
- **Lighting:** dark-ish CanvasModulate + warm PointLight2D pools (lamps), cooler glows for cosmic accents.
- **Audio:** cozy lo-fi / ambient synth & Rhodes loops, retro SFX, escalating rarity jingles (not in slice yet).
- **Data:** JSON configs in `data/`. Central state autoload (`GameState`) with UTC timestamps, ready for server-authoritative sync (Supabase/Firebase) in Phases 2–3.
- **Web build:** single-threaded export (`variant/thread_support=false`) so it runs on GitHub Pages without special headers.
- **Reference images:** stored in `docs/references/` (`sanctuary_concept.jpg`, `t3_celestial_cloud_sea.jpg`). `docs/` has a `.gdignore` so Godot never imports them.

### Repository layout
```
project.godot, export_presets.cfg, icon.svg
.github/workflows/web.yml     # push to main -> web export -> GitHub Pages
data/fishing_drops.json        # fish tables, tiers, odds
scenes/main.tscn               # root: switches between sanctuary and pond
assets/art/                    # baked PNGs + meta.json (anchors, footprints, lights, room origins + room light lists, water palettes)
shaders/                       # water.gdshader (cosmic water), vignette.gdshader
docs/ART_BIBLE.md              # look rules, research, how the art is made (v0.70)
docs/references/               # owner concept renders
scripts/
  game_state.gd    (autoload GameState)  coins, crowns, tackle bag, collection log, time
  save_system.gd   (autoload SaveSystem) versioned JSON save
  input_manager.gd (autoload InputMgr)   adaptive input, InputMap setup
  art.gd           (autoload Art)        loads baked PNGs and reads meta.json
  pixel_art.gd     (autoload PixelArt)   runtime-drawn fish icons, bobber, light texture
  main.gd           scene switching, camera, background, routes ACTION
  world_base.gd     isometric room plumbing: grid<->screen, props, blocks, walkable(); lights + halos + flicker, add_room_lights(), add_water(), add_motes()
  looks.gd         (autoload Looks)      layered characters: colouring, stacking, NPC cast
  creator_ui.gd     character creator / Wardrobe
  dust.gd           world-space dust puffs under the avatar's feet
  sanctuary.gd      starter room
  pond.gd           Tier 1 pond
  player.gd         avatar movement + facing
  fishing.gd        cast / bite / rhythm notes / pulls; draws rod, line, bobber, leaping fish
  grotto.gd         Tier 2 pond (extends pond.gd: same pond/pier logic, cave room)
  nexus.gd          Social Nexus: tier portals (positions from meta.json), fountain, stand
  tycoon.gd         Tycoon Floor: stations on the grid, AStarGrid2D pathing, client queues/service/payments, popups
  client.gd         one client NPC (walks, queues, job orb, patience bar, hearts / angry bubble)
  build_ui.gd       build mode (shop bar, cursor, ghost + synergy lines, expand)
  archetype_ui.gd   business picker on first visit
  station.gd        station visuals (frames, coin badge, Overdrive/jam lights, per-type jam effects)
  station_ui.gd     station panel (collect on open, client stats, synergies, milestones, Chill/Overdrive, upgrade)
  market_ui.gd      Sell & Salvage panel
  modal_ui.gd       base for button panels (tap/click, direction-key navigation)
  touch_controls.gd joystick + ACTION + LOG buttons
  hud.gd            Coins/Crowns, prompts, toasts
  fishing_ui.gd     rhythm note bar + new-entry catch card
  flex_chair.gd     sit-anywhere chair under the avatar (static or animated Crescent swing)
  chair_menu_ui.gd  chair picker
  sfx.gd           (autoload Sfx)        synthesized placeholder sounds
  collection_log_ui.gd
  ui_draw.gd        shared pixel-style panel/text/icon drawing
tools/              dev-only, excluded from export
  flow_test.tscn    headless test: cast, miss a beat, hit 3, catch, save/load
  shot.tscn         drives the slice and saves screenshots (needs a display / xvfb)
  shot_creator.tscn screenshots of the creator and characters (/tmp/nyat_cc)
  art/creator.py    cuts the creator sheets into assets/char (see docs/CHARACTER_CREATOR.md)
  art/gen_art.py    Python (numpy + Pillow) art generator v2; run from repo root. Modules: core.py (ramps, materials, iso painters), chars_hd.py, rooms.py, rooms2.py, props.py, props2.py, preview.py (engine-free scene preview)
HANDOFF.md
```

### Phased roadmap
- **Phase 1 (MVP core, single-player):** tycoon stations, fishing RNG loop, Collection Log, displays/gardens, lighting, save/load.
  - 1a — **Walk & Fish Slice** (in progress): room, avatar, adaptive input, T1 pond, rhythm fishing, Clog, flex chairs, save.
  - 1b — first station + Chill/Overdrive + 1-tap fix; Coins and selling. **Done v0.53**, plus the Social Nexus and the Sell & Salvage stand.
  - Tier 2 pond (Crystal Grotto) done v0.54.
  - **v0.60: Tycoon Floor built** for the Chaos Management Agency (see Section 3 numbers and the Build Status table).
  - Next tycoon candidates: Quirk-Technician NPCs that patrol and fix jams, pop-up dilemmas and special visitors, the Sanctuary Gazette (offline recap), Prestige ("Pivot & Rebrand"), the other four archetypes using the agency as the template, wall/floor decor for the floor.
  - Other candidates: sanctuary build mode (decor, game furniture, displays), Tier 3 pond, Main Storage Vault, pond theme rotations.
  - 1c — garden plot + seeds; display pedestals.
  - 1d — onboarding + archetypes; prestige.
- **Phase 2 (async social & cosmetics):** friend visiting, async trading, tiered outfits, VFX pets.
- **Phase 3 (live public zones):** multiplayer fishing / Trade Plaza, WTB/WTT boards, chat, rare-pull broadcasts.

## 4A. Art Direction (from concept renders, v0.50)

> **v0.70:** the in-game art now follows these renders plus four newer ones (`nexus_plaza_concept.jpg`, `nexus_night_concept.jpg`, `sanctuary_interior_concept.jpg`, and the T3 render). The working rules live in `docs/ART_BIBLE.md`. The notes below remain the description of the target.

Reference files: `docs/references/sanctuary_concept.jpg` (intended sanctuary look) and `docs/references/t3_celestial_cloud_sea.jpg` (example Tier 3 pond). Both are AI-generated concepts: treat them as mood, layout and density targets, not exact designs. Any text inside them (Gazette headlines, labels) is generator noise.

### What both renders share
- **Projection: isometric** (2:1 diamond floor grid, rooms seen from a corner with two visible back walls), Habbo Hotel's projection. Adopted for the game in v0.51.
- **High-detail pixel art** with soft, glowing light: every surface has texture (wood grain, brick, stone paving) and small props fill the space.
- **Lighting language:** warm amber pendant lamps and lantern posts make pools of light, set against cool cyan, teal, violet and magenta cosmic glows. The two temperatures should always be in contrast.
- **Spaces float in a starry void:** the sanctuary room and the T3 island both sit on a dark space background with no surrounding world. This also keeps scenes self-contained and cheap to render.
- **Palette:** dark warm browns (wood, brick), amber/gold (lights, trims, trophies), cyan/teal (tech, specimen tanks, portals), violet/magenta (cosmic water, crystals, neon), lavender-white (clouds).
- **Characters:** 3.5 heads tall (locked, section 4B), not super-deformed; outfits, hats and gear must read clearly. Follower pets trail beside avatars (e.g. a flame-tailed fox).

### Sanctuary (sanctuary_concept.jpg)
- **Room shell:** one large isometric room, wood-plank diagonal floor, two back walls in brick and dark wood panelling with trim, ceiling pendant lamps on cords, neon sign ("N.Y.A.T Co."), framed pictures, floating shelves of trophies and display items.
- **Round porthole window to the Social Nexus:** a large circular window on the back wall showing the plaza with portals and players. Good candidate for the in-room Nexus entrance.
- **Zones in one room (layout reference):**
  - *Cosmic Fishing corner:* a round, glowing nebula pool with a stone rim. This is how the **Cosmic Fishing Rift** furniture should look in a sanctuary. A player sits on a bean bag fishing into it.
  - *Tycoon Station Hub:* chunky sci-fi machines linked by a conveyor belt, with glass tanks, pipes, sparks and floating Coins. Named examples: **Quantum Synthesizer**, **Slime Gacha Extractor**, **Cosmic Seed Sprouter**. A 1-tap fix shows a speech-bubble prompt, sparkles and a "Smooth Sailing" buff chip above the player.
  - *Botanical Garden:* raised wooden planters along a wall with glowing exotic plants (example: **Starlight Lotus**).
  - *Mini-Game Arcade & Lounge:* arcade cabinets with lit screens and gaming chairs.
  - *Mini Poker Table:* green felt oval table with chips and cards, mixed flex chairs around it (bean bag, teddy bear chair, armchairs) on a patterned rug.
  - *Front desk area:* a counter with screens and a gold crown trophy.
- **Sanctuary Gazette:** styled as an old broadsheet newspaper (blackletter masthead, columns, a photo). Use this for the login recap screen.
- **Contradiction in the render:** it labels the poker table and a desk "Crowns Wager". This conflicts with the settled **Coins-only stakes** rule and is ignored. Casino/tabletop games stay Coins or Coins-backed chips only.

### Tier 3 pond (t3_celestial_cloud_sea.jpg — "Celestial Cloud Sea")
Updates and replaces the earlier written T3 visual notes.
- **Floating island** ringed by fluffy lavender clouds, rocky underside with crystals, hanging in space.
- **Wide stone-paved promenade** around the whole pond with railings at the drop-off and grassy, flowered patches with crystal clusters.
- **Large galaxy/nebula pond** in the middle: spiral galaxy, aurora ribbons, stars and drifting clouds in the water, with a stone rim.
- **Four wooden piers** reaching in from different sides so many players can fish without crowding.
- **Hangout space everywhere:** rows of flex chairs, pets, golden lamp posts, specimen display tubes/tanks, pedestals with orbs and crystals.
- **Crowd density:** about 50–60 players visible at once. Shared hubs must handle this many avatars (performance, name-tag clutter).
- **HUD in the render:** top-right stack with Coins, Crowns and a Collection Log button.
- **Camera:** the render is zoomed out to show the whole island. In play the camera stays closer (outfits must be readable) and pans around the island; a zoomed-out "overview" is optional.

### Implications for production
- **Projection change (if approved):** floor becomes 64×32 isometric diamonds (the isometric form of the approved 32×32 tile). Furniture needs 2 drawn facings (the other 2 mirrored), like Habbo. Avatars need 2 drawn directions (front-diagonal and back-diagonal), mirrored for the other 2, plus walk cycles. Joystick and keys map to the four screen diagonals plus straight directions.
- **Art pipeline:** the target is well beyond what can be drawn convincingly in code. Real sprite sheets are needed for avatar layers, furniture and environments; the code-drawn art stays only as placeholder.

## 4B. Avatar proportions (LOCKED by the owner, Dec 21, 2026)

This is the final body. Every avatar, client, NPC and cosmetic is drawn to it. Source of truth for code: `data/avatar_spec.json`. Approved design: `docs/concepts/characters_v1.png`; true-pixel sprites recovered from it: `docs/concepts/avatar/ref_*.png`; measured sheet: `docs/concepts/avatar/proportions.png`. Where any older render (including `docs/references/`) shows bigger heads, this section wins.

**3.5 heads tall.** Measured from the approved adventurer (front). The other approved figures are 101 to 108 px tall, so allow about 4 px either way for hair, boots and pose; the skeleton does not change.

| Measure | Master px | In the game (x 2/3, since v0.85) |
|---|---|---|
| Standing height, hair to sole | **104** | **69** |
| Head incl. hair (height x width) | 30 x 30 | 20 x 20 |
| Eye line / chin / shoulder, from the top | 21 / 30 / 35 | 14 / 20 / 23 |
| Elbow / belt | 54 / 55 | 36 / 37 |
| Fingertips / tunic hem | 69 / 70 | 46 / 47 |
| Boot cuff / sole | 83 / 104 | 55 / 69 |
| Width: body with arms / feet stance | 38 / 31 | 25 / 21 |
| Canvas, all layers | 128 x 144 | 85 x 96 |
| Feet anchor in the canvas | (64, 136) | (43, 91) |

**World scale (v0.85, owner feedback: "the player is too small compared to everything else").** A person is 69 world units. Build props to that: chair seat 17 (knee), table 17 (low), counter 26 to 29, doorway or portal opening at least 80, room wall 120. Size is one constant, `Looks.SCALE`; never scale one character on its own. The Nexus houses are still smaller than life (their doors are about waist to chest high) and get fixed when the Nexus is rebuilt.

**Cosmetic slots** (master px from the top of the hair; negative is above it). Zones overlap on purpose so clothes layer.

| Slot | Zone (y) | Notes |
|---|---|---|
| Head | -32 to 34 | hats, hair, helmets; 32 px of headroom above the hair |
| Torso | 30 to 72 | includes sleeves, belt and hem |
| Legs | 55 to 90 | tucks under the torso and into boots |
| Feet | 80 to 104 | |
| Back | full canvas | wings and capes, up to 128 px wide |

Front view draw order: back, body, legs, feet, torso, head. In the back view the Back slot draws last. All layers share the same canvas and anchor so any item fits any avatar without per-item offsets.

**In the game since v0.84 as layers** (`tools/art/creator.py`, `scripts/looks.gd`, `data/creator.json`). Slots: hair, hat, top, bottom, shoes, glasses, gloves, wrist, back. The female body keeps the same height, head and anchor with a narrower waist and shoulders. Idle, blink, 8-frame walk, sit and fishing are made by moving cut-out parts by whole pixels, so every item follows every pose; hand-drawn frames would still be better. In the back view the Back slot draws over the hair, under the hat. `chars_hd.py` now only makes the merchant.

## 5. Decision Log, Contradictions & Open Questions

### Settled
- **Pixel look (owner, Dec 22, 2026): everything matches the approved concept `docs/concepts/characters_v1.png`.** Visible pixels, clear steps of shade, dark outline, no soft gradients or smoothing. **The rest of the game must match the characters:** one pixel size everywhere. Today room art uses pixels 1.5 times bigger than character pixels (1 world unit against 2/3), so rooms, props and the Nexus get redrawn on the character pixel grid (a floor tile = 96x48 character pixels) and pass through `tools/art/mannequin/pixelize.py`.
- **Final male and female bodies approved (Dec 22, 2026);** the walk keeps the head level. No visible bobbing.
- **Gloves are their own body slot and their own tradeable item (owner, Dec 22, 2026).** Never draw gloves as part of a top or armour; tops end at the wrist.
- **Clothing is never recolourable (owner, Dec 21, 2026).** A set is released in one style and stays that way. Item art ships exactly as drawn; remove the clothing colour swatches from the creator when the new art goes in.
- **Clothing stays as individual pieces (owner, Dec 21, 2026; not negotiable).** The gacha gives set pieces one at a time and players trade to complete sets, so every hat, top, bottom, pair of shoes and accessory must be ownable, tradeable and wearable on its own and mix with everything else. Never merge clothes into whole outfits to make the art easier.
- **The v0.84/v0.85 character art is rejected (owner, Dec 21, 2026):** flat colours, odd faces, clipping, a chipped backpack and a stiff walk. The approved art in `docs/concepts/characters_v1.png` is the quality bar. Causes: items turned grey to recolour them, pieces cut out of separate drawings, and a walk made by sliding cut limbs. The size (69 units) and the creator screen are fine and stay.
- **(v0.85) Characters are 69 world units tall** (was 52), so furniture sits at the right height beside them.
- **(v0.84) Two body styles, male and female, sharing one skeleton** so poses, hats and accessories work on both. Creator minimum set by the owner: 8 + 8 haircuts, 4 hats, 4 tops, 4 bottoms, 4 shoes, and open slots for gloves, glasses, wristwear, backpacks and more.
- **(v0.83) Art is made at double density:** 104 px avatar, 128x64 px floor tiles, 2 art pixels per world unit. Owner's reason: faces, eyes, expressions, hair and outfits must be readable. World units, collision and UI coordinates are unchanged (640x360 logical view).
- **(v0.82) Avatar proportions are final:** 3.5 heads, 104 px master sprite, section 4B.
- **Fishing odds:** T1 up to 1-in-500, T2 up to 1-in-5,000, T3 up to 1-in-50,000, Cosmic 1-in-100,000 with global announcement; stepping-stone drops in every tier.
- **Rotations:** T1 weekly, T2 biweekly, T3 monthly.
- **Casino/tabletop stakes:** Coins or Coins-backed chips only. Older Crowns friendly-wager idea superseded.
- **Clog-gated tiers** with theme rotation inside each tier's bracket.
- **(v0.49) Crowns faucet:** Salvage NPC only; no real-money Crowns.
- **(v0.49) Crown sinks:** 2% trade tax (tunable), Crowns Gacha, Booth Plot fee (proposed).
- **(v0.49) Daily salvage limit**, resets on server time.
- **(v0.49) Server time** for all timed systems in the live game.
- **(v0.52) Fishing is a rhythm game:** note bar along the bottom, hit on the beat, one fish per 3 consecutive hits, beat continues (supersedes the v0.49 pulsing button). Haptics stay optional.
- **(v0.52) Catch feedback:** small fading preview box for regular catches; the full card only for brand-new Collection Log entries.
- **(v0.52) Sit with X:** sit anywhere in the equipped flex chair. Three test chairs (Common, Rare, Ultra-Rare with effects).
- **(v0.49) Fishing input:** ~~big pulsing on-screen button~~ (superseded v0.52); haptics optional.
- **(v0.49) Tiles:** 32×32.
- **(v0.51) Projection: isometric**, the same angle as the concept renders, for every space. 64×32 diamond tiles.
- **(v0.51) HUD position:** Coins / Crowns / Tackle Bag panel and Collection Log button top-right, as in the T3 render.
- **(v0.53) Social Nexus is the hub:** sanctuary and ponds connect through it; one portal per fishing tier plus home.
- **(v0.53) Tier 2 unlock:** 9 Collection Log entries (a complete Tier 1 log).
- **(v0.55) Daily salvage cap raised to 100 Crowns** (owner call). Safe while there's no trading, since Crowns can't be spent yet. **Revisit in the balance pass before trading goes live:** total Crowns created per day = players × cap, so the cap must be weighed against the Crown sinks (2% trade tax, Crowns Gacha, booth fees), none of which exist yet. Option to consider then: diminishing salvage returns instead of a hard cap.
- **(v0.54) Tier 3 unlock:** 18 Collection Log entries (all 9 of Tier 1 + 9 of Tier 2's 12).
- **(v0.54) Harder tiers get harder note patterns** (doubles and holds), configured per pond.
- **(v0.53) Sell & Salvage stand lives in the Nexus.**
- **(v0.60) The tycoon has its own floor.** Each sanctuary has an amber portal to a separate Tycoon Floor; the sanctuary itself becomes a blank-canvas hangout (decor, game furniture, chat, loot displays). The Quantum Synthesizer moved to the Tycoon Floor.
- **(v0.60) First archetype: Chaos Management Agency,** built fully as the template for the other four.
- **(v0.60) Free grid placement** of stations with adjacency synergies (not fixed slots).
- **(v0.60) Living business:** NPC clients arrive, queue, get served and pay; jams and waiting cost patience and Hype.
- **(v0.49) Engine/deploy:** Godot 4.3, GL Compatibility, auto web export to GitHub Pages; first build is the Walk & Fish Slice rather than the whole Phase 1 prompt at once.

### Open — needs owner decision
- **What is a full clothing set?** The plan says 5 slots (head, torso, legs, feet, back) and 25-item capsules (5 sets x 5 slots). Gloves are now a separate slot, and the creator also has glasses and wristwear. Decide set size before designing gacha odds.
- **Rare fish pace (v0.80):** at the estimated 150 to 500 fish a minute, a 1-in-5,000 fish takes about 10 to 33 minutes and a 1-in-50,000 fish about 2 to 6 hours. Measure in play before Tier 3 or trading.
- **v0.80 systems not reviewed by the owner:** Flow fishing, the UI restyle, the star ladder and Rush Hour.
- **Character tool research (Dec 27, 2026):** PixelLab (pixellab.ai) added swappable equipment in Dec 2026: a bare base character, items per slot (head, hair, top, bottoms, shoes, shoulders, back, arms, hands, waist), each on its own layer and dressed onto animations. It has an MCP server for Claude (https://api.pixellab.ai/mcp). $12/month for 2,000 generations; free trial of 40. Marked experimental. Known limits: standard/pro characters max 128 px including hats and back items, no true isometric camera (low top-down with diagonal facings instead), stiff walks reported, trousers may come out too short under tunics, sharing items between male and female not documented. Proposed: test with the approved adventurer before drawing any more clothes by hand. Fallback: Meshy 3D walk (Dead Cells used 3D models rendered to pixels) or our mannequin method. Never put the PixelLab key in chat or in this repo.
- **Character art route (Dec 22, 2026):** Meshy 3D model turned into pixels moves much better than drawn frames and comes with a run (`docs/concepts/model3d/README.md`). It only works for the game if its clothes can be split into separate pieces; test that before drawing or modelling any clothes.
- **New character art method: test passed and look approved (Dec 22, 2026). Now finishing both bodies.** Every item is drawn for every frame on a pink mannequin, then the pink is removed, so pieces stay separate and mix. Details, sheets and known flaws: `docs/concepts/mannequin/README.md`. Not in the game yet. When approved: female body, fishing pose, final faces, then redraw the creator items and replace `assets/char`.
- **Creator unlocks:** which looks are free at the start, and which are bought with Coins or Crowns or found while fishing.
- **(v0.70) Camera distance:** integer scaling fixes the view at 640x360 world pixels on 720p/1080p screens (about 12% closer than the approved 0.7 zoom). If it feels too close, the options are a 2x-only mode on large screens or drawing a smaller-scale art set.
- **(v0.70) Agency theme:** re-themed from sci-fi lab to cozy arcane office to match the references. Confirm or ask for a different flavour.
- **(v0.50) Art production:** who makes final sprite art (artist, commissioned, or AI-assisted then cleaned up). Avatar size is settled, section 4B.

### Deferred / TBD
- Economy numbers (payouts, costs, market values, stake caps, offline cap, tending reductions, salvage cap amount, booth fee).
- ~~Collection Log threshold for T3~~ (set v0.54: 18).
- The 4 Rift-exclusive catches.
- New-account trade restriction rules.

### Notes
- (v0.50) Concept render shows "Crowns Wager" on casino furniture: superseded by the Coins-only rule; ignore.
- Version/date collision: an imported PDF was titled v0.42 / Nov 28, 2026 while v0.42–v0.47 were already used; renumbered to v0.48 dated Nov 27, 2026.

## 6. Gotchas for Developers
- **(v0.83) Double-density sprites:** draw at 2x and add `"scale": 0.5` (props; characters use `Looks.SCALE` = 2/3) to the sprite's entry in `meta.json` (anchor and light are in that sprite's own pixels; footprint stays in tiles). `Art.apply_density()` handles size, linear filter and `shaders/crisp.gdshader`, which keeps pixels even when one art pixel is 1.5 screen pixels (iPad, 1080p). `add_prop`, `add_hanging`, flex chairs and `Art.pose()` all support it. Rooms, props and stations are still the old single-density placeholders; room images and water masks do not have density support yet.
- **(v0.84) Characters are composed at runtime.** Never load `avatar_*`, `client_*` or `helper_*` sprites: they are gone. Use `Looks.compose(look)` and `Looks.pose()`. `assets/char/*.png` are imported as `Image`, not textures, and are made by `creator.py` (not `gen_art.py`).
- **(v0.84) A composed sheet costs about 25 ms the first time on a desktop** (recolouring). NPC looks are a fixed cast of 10 built a piece per frame by `Looks.warm_cast()`; don't generate a new look per client.
- **(v0.83) The merchant and approved avatar art** come from `docs/concepts/avatar/ref_front.png` and `ref_back.png`; the generator needs those files.
- **(v0.80) All UI goes through `scripts/ui_draw.gd`.** `button()` with an empty label draws a dark "slot" for callers that paint their own icon and light text; with a label it is a parchment button with dark text. Text on `paper()` must use `UiDraw.PAPER_INK`.
- **(v0.80) Fishing volume and economy are tied.** `FISH_GOOD`, `FISH_PERFECT`, `FLOW_AT`, `STAR_BONUS` in `fishing.gd` set fish per minute; `sell_coins` in `economy.json` was cut to match. Change them together.
- **(v0.80) `record_catch` no longer saves on every fish** (new entries save at once, the rest every 4 s and when fishing ends via `GameState.flush_save()`).
- **(v0.80) Business ladder data** lives in `economy.json -> tycoon.ranks / rush / helper`; goal keys are resolved in `GameState.goal_value()`. New `tycoon` save keys must be added to the default dict in `game_state.gd` or they will not load.
- **(v0.70) Pixel scale is integer-only.** Base viewport 640x360, `stretch/scale_mode="integer"`, `CAMERA_ZOOM = 1.0`. Don't scale sprites or zoom the camera by fractions (build mode's fit-the-floor zoom is the one exception and looks softer).
- **(v0.70) Art is generated, not hand-edited.** Change `tools/art/*.py` and run `python3 tools/art/gen_art.py` (it deletes and rewrites every PNG in `assets/art/`), then let Godot re-import. Hand-made PNGs would be overwritten: if real art arrives, remove that sprite from the generator.
- **Frame names:** poses are `<front|back>_<pose>` keys in a composed look; the merchant is `npc_merchant_0/1`.
- **(v0.70) Room art is painted fully lit;** the dusk comes from `set_ambient()` and the warmth from lights. A room with no lights will look flat and dark-violet. Wall lights come from `meta.json` via `add_room_lights()`.
- **(v0.70) Water is a shader over a mask** (`water_pond.png`, `water_grotto.png`: alpha = water, red = depth). The room PNG still has baked water underneath as a fallback. Pond shape numbers must still match between `rooms2.py` and `pond.gd`.
- **Web export must stay single-threaded** (`thread_support=false`); threaded builds need COOP/COEP headers that GitHub Pages doesn't send.
- **Touch events also arrive as emulated mouse events.** `InputMgr` ignores those so touching the screen doesn't flip the game into keyboard mode.
- **All time goes through `GameState.now_unix()`.** Never call `Time.get_unix_time_from_system()` directly in gameplay code.
- **Odds live in `data/fishing_drops.json`**, not in code. Weights are "1 in N" values; the roller converts them.
- **Placeholder art is generated in code** (`pixel_art.gd`). When real sprites arrive, replace the texture getters there; scenes don't need to change.
- **Pages setting:** the repo's Settings → Pages → Source must be "GitHub Actions".

- **Testing locally:** `godot --headless --path . res://tools/flow_test.tscn` must print `FLOW TEST PASSED`. In tests, await `process_frame` before `Input.action_press`, or the press lands after nodes have processed and is missed.
- **Fishing timing lives in `fishing.gd`:** `TEMPOS`, `WINDOW_GOOD`, `WINDOW_PERFECT`, `EARLY_GRACE`, `NOTES_PER_FISH`, `GIVE_UP_MISSES`, `COUNT_IN`; note travel time is `LEAD` in `fishing_ui.gd`. Web builds add some input latency, so keep the Good window generous.
- **Fish rate vs. odds (flag for the economy pass):** perfect play pulls a fish every ~1.6–2.5s, so the T1 1-in-500 ceiling arrives in roughly 15–20 minutes of steady play. Fine for T1, but T2/T3 odds and Coin values must be tuned against this rate.
- **Piers:** over the water, collision keeps the player off a pier's long edge strips; where a pier sits on land it's ordinary ground, so you can step on from the side (v0.56). Shore end always open (`on_pier_deck` / `walkable` in `pond.gd`). The flow test walks onto every pier and walkway from the shore and from the side.
- **Flex chairs sort just behind the avatar** (node placed 1px higher) so the avatar always draws on top; the Crescent swing moves the avatar's sprite (not its position) to follow the seat.

- **Art pipeline:** edit `tools/art/gen_art.py`, run `python3 tools/art/gen_art.py`, commit the PNGs. Every sprite's anchor/footprint/light lives in `assets/art/meta.json`; when real art replaces a PNG, keep or update its entry. `tools/art/` has a `.gdignore`.
- **Pond shape lives in two places:** `pond_island()` in the generator and `pond.gd` (`in_area`, `pond_d`, piers). Pond and pier numbers are passed through `meta.json`, but the island outline formula is duplicated: change both together or collision won't match the art.
- **Footprints block movement** (grown by the player radius 0.2). Set `solid = false` in `add_prop` for walk-through decor like reeds.

- **Adding a pond:** add its fish and a `ponds.<id>` entry (with `rhythm`) to `data/fishing_drops.json`, give the tier a `pond_id`, generate its room in the art generator (pond/pier numbers go to `meta.json`), make a scene script extending `pond.gd` that sets `pond_key`, and register it in `main.gd` (location map) and `nexus.gd` (`POND_SCENES`).
- **Rhythm chart:** `fishing.gd` builds notes lazily (`note(k)`, `note_time(k)`); a hold skips the next beat, and specials never come back to back. The UI and the flow test read the same chart.
- **Stations are typed instances.** `GameState.stations` maps an instance id (`quantum_synthesizer_1`) to its state, including `type` and `pos` (back corner on the floor grid). Type definitions live in `data/economy.json` → `stations`. Save format v2; `SaveSystem._migrate` moves v1 saves (one untyped station) onto the floor.
- **Placement rules:** `GameState.can_place` (on the floor, no overlap, clear of the client door and the portal home), then `tycoon.candidate_ok` also requires every client spot to stay reachable from the door (AStarGrid2D at half-tile cells).
- **Client spots:** each station's service spot is just in front of its lit (+gy) face; Twin Chambers adds a second. Queues extend away from that spot.
- **Clients only run on the Tycoon Floor.** Away from it, stations still earn passive Coins (Chill rate) but there's no client income.
- **Station numbers live in GameState, visuals in `station.gd`.** `GameState.tick_stations(dt, present)` runs every frame from `main.gd`; `present` is true only on the Tycoon Floor outside build mode. Offline time is credited once at startup by `apply_offline()` using each station's `last_unix`.
- **Crowns are created in exactly one function: `GameState.salvage()`.** Keep it that way (single faucet).
- **Nexus portal positions** come from `NEXUS_PORTALS` in the art generator via `meta.json`, so the floor's blue spokes always point at the portals.
- **Interactable prompts** may be a String or a Callable returning a String (used for live prompts like "collect 34 Coins").

## 7. Changelog
- **v0.85 (Dec 21, 2026):** characters a third bigger everywhere (player, clients, Intern, merchant); sitting, rod, shadows, bubbles, step length and queue spacing refitted; portals taller; scale checks added to the flow test.
- **v0.84 (Dec 21, 2026):** character creator and Wardrobe; layered looks for the player, 10 varied clients and the Intern; looks saved and repaired on load; Sanctuary spawn moved out from behind a lamp; old single-piece avatar sprites removed. Meshy: 7 images, 63 credits.
- **v0.83 (Dec 21, 2026):** double-density art support; approved humanoid avatar in game with idle, blink, walk, sit, fishing and a happy face; clients, Intern and merchant on the same body; seated avatars rest hips on the seat. Known gap: clients and the Intern lost their hats, horns and capes, which return as real cosmetics.
- **v0.82 (Dec 21, 2026):** avatar proportions locked from the approved concept sheet (section 4B, `data/avatar_spec.json`, `tools/art/avatar_spec.py`). No gameplay change.
- **v0.81 (Dec 21, 2026):** owner direction: the build is a rough draft with placeholder art; **no chibi avatars** (humanoid proportions, ~3 to 3.5 heads). Handoff and art bible corrected. Meshy concept renders of the target look added in `docs/concepts/`.
- **v0.80 (Dec 21, 2026):** cosy UI restyle (shared `ui_draw.gd`, Fredoka font, HUD to-do card, key-cap prompts, result cards); fishing reworked for volume (fish per hit, Flow x1-x4, star notes, non-blocking new-entry card, fish-shaped notes) with sell values rebalanced and the bag saved as counts; business ladder (5 stars x 3 goals), Rush Hour with combo and grades, Imp Intern helper (`scripts/helper.gd`), VIPs unlocked by star 3; 94 flow checks.
- **v0.70 (Dec 21, 2026):** full visual overhaul. New art generator (`tools/art/` v2) with hue-shifted palette ramps and banded shading; placeholder characters with 6-frame walk (proportions since rejected: no chibi); Sanctuary, Nexus (now twilight, with two houses, capsule machines, plaza dressing), Sunlit Park Pond, Crystal Grotto and all three Tycoon Floor sizes repainted; stone-arch portals; new stations, chairs, props, aquarium, sky backdrops. Engine: 640x360 integer scaling at zoom 1.0, per-light halos and flicker, room light lists from meta.json, cosmic water shader, motes, vignette, dust puffs, distance-driven walk animation, softer camera. Added `docs/ART_BIBLE.md` and four reference renders.
- **v0.1 – v0.47 (Nov 26–27, 2026):** design evolution across prior threads and the merged PDF handoff (see sections above).
- **v0.48 (Nov 27, 2026):** marked the 4 Rift-exclusive catches TBD.
- **v0.49 (Nov 27, 2026):** moved the handoff into the repo as `HANDOFF.md`. Added economy guardrails (Salvage-only Crowns faucet, no real-money Crowns, 2% trade tax, Crowns Gacha + booth fee sinks, daily salvage limit, anti-RMT note, healthy-economy principle). Confirmed server time, 32×32 tiles, pulsing-button fishing with optional haptics. Added Build Status, repo layout, gotchas. Started the Walk & Fish Slice.

- **v0.50 (Nov 27, 2026):** added both concept renders to `docs/references/` and wrote Section 4A Art Direction (projection, lighting, palette, sanctuary zones, T3 pond layout and crowd density). Restored the T3 visual notes the v0.49 rewrite had dropped, now expanded in 4A. Flagged the isometric-vs-top-down projection and the art pipeline as open decisions. Added `docs/.gdignore` so reference images aren't imported into the game.

- **v0.51 (Dec 2, 2026):** rebuilt the Walk & Fish Slice in **isometric** (owner approved, same angle as the renders). New grid-space engine (movement, sliding collision, footprint-centre y-sorting, overhead layer), 4-facing avatar with walk and sit, isometric sanctuary (brick and panel walls, porthole to the Nexus, cosmic window, neon sign, pendant lamps, bookshelf, sofa, rug, rickety chair, portal) and Sunlit Park Pond as a floating park island at golden hour with two piers. Added the Python placeholder art generator and `Art` autoload. HUD moved top-right. Flow test extended (can't walk into the pond).

- **v0.52 (Dec 3, 2026):** fixed piers (couldn't walk onto them from the shore). Fishing rebuilt as a rhythm game: sliding notes on a bottom bar, beat sounds, Perfect/Good/Miss/Early judgements, a fish every 3 hits in a row with the beat continuing, fading preview boxes for regular catches and the full card only for new Collection Log entries. Added sit-anywhere flex chairs on X with three test chairs (Rickety Wooden Chair, Royal Crown Throne, Crescent Dream Swing with effects), a chair picker, a touch SIT button and synthesized placeholder sounds. Flow test now covers piers, rhythm fishing and chairs (20 checks).

- **v0.53 (Dec 3, 2026):** added the Social Nexus (floating stone plaza with fountain, home portal and colour-coded Tier 1/2/3 portals with live unlock labels; Tier 2 unlocks at 9 log entries, Tier 3 TBD; T2/T3 ponds not built yet). Added the Sell & Salvage stand with a merchant NPC (sell for Coins, salvage for Crowns with a 40/day UTC cap). Added the first tycoon station, the Quantum Synthesizer, in the sanctuary (Coins storage, Chill/Overdrive, chaos jams with a 1-tap fix, Smooth Sailing buff, upgrades, offline Chill earnings with a welcome-back toast). New `data/economy.json` with placeholder numbers. Flow test now has 51 checks.

- **v0.54 (Dec 3, 2026):** added the Tier 2 pond, **Crystal Grotto** (isometric crystal cave, luminous pool, two stone walkways, 12 Collection Log entries including the new Exotic rarity and the 1-in-5,000 Prismatic Arowana, Crystal Geode Chest container, new fish shapes: eel, tall-finned, crab). Rhythm fishing now uses a per-pond note chart with **double notes** and **hold notes** (Grotto only). Collection Log has a tab per pond and opens on the pond you're at. Tier 3 unlock set to 18 entries. Economy values for Exotics added. Flow test now has 57 checks.

- **v0.55 (Dec 4, 2026):** daily salvage cap raised from 40 to 100 Crowns; flow test updated.
- **v0.56 (Dec 4, 2026):** owner feedback: movement felt icy, piers couldn't be entered from the side, camera too close. Movement now accelerates and stops almost instantly, and diagonal input follows the floor grid. Piers can be stepped onto from the side where they sit on land. Camera zoomed out to 0.7. Flow test adds side-entry and no-sliding checks (59 checks).

- **v0.60 (Dec 4, 2026):** owner direction: focus on the tycoon. Built a separate **Tycoon Floor** (amber portal in the sanctuary) with an archetype picker and a fully working **Chaos Management Agency**: Intake Desk, Quantum Synthesizer, Slime Containment Vat, Containment Pylon; NPC clients who check in, queue, get served and pay, with patience, walk-outs, VIPs and Hype-driven arrivals; station-specific jams (Phase Desync sparks, Slime Overflow puddle, Paperwork Avalanche); Lv 5 / Lv 10 milestone upgrades; Coolant Loop synergy and Containment Field aura; build mode with a shop, ghost preview, synergy lines, path-safe placement and moving; floor expansions (10×8 → 14×10 → 18×12). The sanctuary is now the hangout space. New agency art (three floor sizes, three stations, four client looks, amber portal). Save format v2 with migration. Flow test now has 82 checks.

## 8. Original Phase 1 Starter Prompt (reference)
The full Phase 1 scope from the pre-Claude brainstorm, kept for reference. It is being built incrementally (see roadmap 1a–1d) rather than in one pass.

1. **Architecture & data:** `data/economy_config.json` (non-exponential scaling, TBD numbers, Coins-only stake caps), `data/archetypes.json` (5 archetypes × 3 stations + synergy rules), `data/fishing_drops.json` (tier pools, odds, Clog thresholds TBD, 4 Rift slots TBD, theme variants, container catches), `data/botanical_seeds.json` (timers up to 7-day / 30-day, care reductions TBD), and a decoupled state/action dispatcher with UTC timestamps.
2. **World, lighting & avatar:** oblique y-sorted tilemaps, CanvasModulate + PointLight2D, proportionate avatar with 4/8-way facing, 5 cosmetic layers, sit-chair and pet layers.
3. **Input & UI:** WASD/arrows + mouse on desktop; floating joystick + tap on mobile; responsive CanvasLayer HUD (Coins, Crowns, Room Hype, nav), Vault, Tackle Bag, Clog overlay, safe-area aware.
4. **Gameplay:** onboarding & archetypes; station chaos & maintenance; fishing (3-pulse, Clog milestones, rotations, Auto-Fish, Cosmic broadcast, containers); gardens; three-way drop loop; prestige with safety guards.
5. **Audio & save:** audio manager with rarity jingles; versioned JSON save with schema migrations.

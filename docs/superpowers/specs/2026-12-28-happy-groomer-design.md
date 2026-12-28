# Happy Groomer — Design

Date: 2026-12-28 (revision 2: scope grew from a quick "satisfying" shaver to a
grooming simulation)
Status: awaiting approval
Working title: "Happy Groomer" (from the project folder name; final store name is undecided)

## Intent

A 3D mobile pet grooming simulation. An owner brings in a dirty, matted cat or
dog with a specific request. The player washes it, works out the mats, clips
and scissors the coat to match the request, and is paid according to how well
the result matches. Earnings buy better tools.

The owner of this project wants to publish it on the App Store and Google Play
and earn money from it. This is their first game. They will not write code; the
coding agent writes all of it, and the owner does only what cannot be automated
(store accounts, device testing, the few editor clicks with no CLI equivalent).

## Goals

- Every grooming step is done by hand with the finger, region by region.
  Nothing is a single tap.
- Each step feels good on its own: responsive, with particles, sound, haptics.
- The player's skill matters: the result is compared with the customer's
  request and paid accordingly.
- Tools are bought step by step and are functionally different.
- Shippable to iOS and Android from one project; earns through ads and
  purchases.
- Few hand-made art assets; variety comes from data and code.

## Non-goals (first release)

- Salon decoration, staff, multiple rooms.
- Dressing up, accessories, dyeing, nail and teeth care.
- Animals other than cats and dogs (explicitly no sheep).
- Accounts, backend, cloud save, multiplayer, leaderboards.
- Kids-category listing (audience is teens and adults).

## Anti-goals

- Any step that lags behind the finger or drops frames on a mid-range phone.
- A step that completes with one tap or by itself.
- An animal that looks hurt or scared. Mistakes cost money, never show injury.
- A first release so large it never ships (see Phases: the game is playable
  and testable after each phase).

## Decisions made by the owner

| Decision | Choice |
|---|---|
| Core mechanic | Drag a finger; fur falls off where it passes |
| Purpose | Publish and earn money |
| Look | 3D, cute stylized |
| Animals | Cats and dogs only, in several breeds |
| Engine | Godot 4 |
| Who codes | The coding agent writes everything |
| Washing | Manual: apply foam, rinse with water, clean region by region |
| Mats | Opened one by one with a dematting tool |
| Clippers | Several models, bought progressively |
| Clip length | Adjustable guard number; not everything is cut to one length |
| Scissors | Several kinds (sharp, rounded, …) |
| Success | The pet's owner comes with a request; payment depends on how well it is met |

Everything else in this document is the design author's proposal.

## Approaches considered

**Engine**

1. **Godot 4 — chosen.** Free, no revenue share. Scenes and resources are text
   files, so the agent can author almost the whole project. Trade-off: ad
   tooling is less mature than Unity's.
2. Unity. Best ad/analytics ecosystem, but much of the work is manual editor
   work that a first-time owner would have to do from instructions.
3. three.js in a native wrapper. Fastest iteration, but shell fur in a WebView
   is a performance risk on cheap Android phones.

**Look**

1. 2D illustration with an erasable fur layer. Cheapest; rejected by the owner.
2. **3D stylized — chosen.**

**Game shape**

1. Quick "satisfying" shaver: one tool, shave to 100%, next animal. This was
   revision 1; the owner replaced it.
2. **Grooming simulation with customer requests — chosen.** More work (roughly
   2–3×), but longer play sessions and a natural shop for monetisation.
3. Full salon tycoon (decoration, staff, queues). Deferred; can be layered on
   later.

## How it works

### One customer

```
 Order card              Stages                         Result
┌───────────────┐   1 Wash  →  2 Demat  →  3 Cut   ┌──────────────┐
│ Pamuk (Persian)│                                  │ Clean   ✓    │
│ Body:  #3      │                                  │ Mats    5/5  │
│ Head:  scissors│                                  │ Body #3  92% │
│ Legs:  #2      │                                  │ Head     78% │
│ Tail:  leave   │                                  │ ★★☆   +140   │
└───────────────┘                                  └──────────────┘
```

1. **Order.** The owner hands over the pet with a card: a target per body
   region (head, body, legs, tail). A target is a guard number, "scissor
   finish", or "leave as is".
2. **Wash.** Wet the coat with the shower head, rub shampoo into foam, rinse
   the foam off. Dirt only comes off where foam was worked in and then rinsed.
   Drying is a short automatic shake-and-towel animation (not a manual step in
   the first release).
3. **Demat.** Mats are visible knots at fixed spots. Each needs several short
   strokes of the dematting comb to open. A clipper cannot cut through a mat;
   it buzzes and refuses, so mats come first.
4. **Cut.** The player picks a clipper and a guard number, or scissors, and
   works region by region. The order card stays visible. Cutting is
   irreversible: a region cut shorter than requested cannot be fixed.
5. **Result.** Each part is scored and the owner pays: base price × score,
   plus a tip for three stars. The player may hand the pet over at any time;
   unfinished work simply scores lower.

### Scoring

- Cleanliness: share of dirt removed (foam left on the coat counts against it).
- Mats: opened / total.
- Each region with a length target: how close the fur length across that region
  is to the target. Too long loses a little, too short loses more.
- "Leave as is" regions lose points if cut.
- Weighted total → 1–3 stars → payment.

### Tools

| Tool | What differs between models |
|---|---|
| Shower head, shampoo | First release: one of each |
| Dematting comb | One model; later models need fewer strokes |
| Clippers | Blade width (brush size), cutting speed (passes needed), and which guard numbers they accept. The starter is narrow and slow with guards #2–#3; better ones are wider, faster and add #1 and #4 |
| Guards | #1 (shortest) to #4 (longest). A clipper with guard N cuts fur down to length N and never below |
| Scissors — sharp/straight | Fast, precise, small cut area; used for the "scissor finish" length and for shaping edges. Not allowed near the face (see below) |
| Scissors — rounded tip | Slower, but the only cutting tool that works in the face zone (around eyes, nose, ears) |

**One length scale.** Fur length is a single value from 0 (skin) to 1 (longest
coat in the game). Fixed points on it, shortest to longest: guard #1, #2, #3,
#4, then "scissor finish" (a neat long trim, longer than #4), then the breed's
natural coat. Each breed's fur length map says how long its coat starts in each
region. An order never asks for a length longer than the coat already is in
that region, so short-haired breeds get short targets or "leave as is".

**Scissors gesture.** Scissors use the same drag as the clipper: while the
finger moves, the blades snip in rhythm and fur under them is cut to the
scissor-finish length, with a small cut area for precision. No separate tap or
pinch gesture in the first release.

**Face zone and scoring.** The face zone is excluded from the head region's
length score, so "Head: #3" is achievable with a clipper. Some orders add a
separate "tidy the face" line, which is scored only inside the face zone and
can only be done with rounded scissors.

In the face zone, clippers and sharp scissors do not cut: the pet pulls its head
back and the stroke is wasted. No injury is shown.

### Money and progression

- Coins are earned per customer and spent in the tool shop.
- Customers become more demanding (more regions, mixed lengths, more mats,
  dirtier coats) and new breeds appear as the player's salon level rises.
- No decoration or staff in the first release.
- Saved locally: coins, owned tools, salon level, unlocked breeds, settings,
  "ads removed" flag.

### Earning real money

- Interstitial ad between customers (not before the third; never mid-groom).
- Rewarded ad: double the payment for the customer just finished.
- Purchases: remove ads; coin packs.
- Google AdMob through the Godot AdMob plugin; consent prompt (GDPR/ATT) on
  first launch.

### Technical core

All stages share one technique: **painting into textures laid out in the
animal's UV space.** A touch is ray-cast against the animal, converted to a UV
coordinate, and a soft brush is painted into the layer the current tool affects.

| Layer | Meaning | Changed by |
|---|---|---|
| Fur length | Remaining length per texel | Clippers clamp it to the guard length; scissors to the scissor length |
| Dirt | How dirty | Reduced where foam is rinsed off |
| Foam | Lather amount | Added by shampoo rubbing, removed by water |
| Wetness | Wet look | Added by water, cleared at drying |

Static maps per body model: region map (head/body/legs/tail, for scoring and
order targets), face zone, and areas excluded from scoring.

- Fur is drawn with **shell texturing**: the mesh rendered as a stack of
  slightly inflated layers, each discarding pixels by noise so the stack reads
  as strands. The fur length layer scales it. Dirt tints it, wetness clumps and
  darkens it, foam is drawn on top.
- Shell count is a quality setting (start around 12–16 on mobile, tune on a
  real device).
- The animal holds a **static pose** while being worked on (skinned animation
  would make touch-to-UV lookup much harder). Liveliness comes from whole-body
  squash/tilt tweens, blinking, head pull-back and a happy face at the end.
- Head and body are one mesh with one UV, because breeds are recognised by
  head fur.
- Rotation: drag on empty space or use rotate buttons; free yaw plus limited
  pitch. Belly, inner legs and paw pads carry short fur and are excluded from
  scoring, so nothing required is out of reach.
- Mats are separate small objects attached to the surface, with a stroke
  counter each.
- Particles: fur clumps when cutting, water spray, foam bubbles.

Requirement this places on models: a **non-overlapping UV unwrap** and smooth,
simple geometry. Most low-poly packs map every face onto a colour palette, so
pack models need re-unwrapping in Blender before use.

### Breeds as data

A breed is a data resource, not a separate model: base body (2–3 per species),
fur length map, colour and pattern, typical matting and dirt. Example breeds:
Persian, tabby, Maine Coon, Siamese; poodle, Pomeranian, golden retriever,
Shih Tzu. Customers and their orders are generated from the breed list, the
player's salon level and a seed, so no per-level authoring is needed.

### 3D models

- **Prototype:** a free CC0 cat and dog (e.g. Quaternius), re-unwrapped.
- **Release:** simple rounded base bodies built in Blender by the agent through
  the connected Blender tooling, with separate head details (eyes, nose, ears,
  whiskers). The fur covers the body, so the body only needs clean shape and
  UVs; cuteness is carried by the face and proportions.
- **Fallback** if those do not look good enough: buy one consistent stylized
  cat/dog pack (roughly $20–60) after reading its licence, and re-unwrap it.
- Tools, tub, table, room backdrop: CC0 props or simple Blender shapes.

### Phases

Each phase ends with something the owner can play on a phone.

| Phase | What | Done when |
|---|---|---|
| 0. Feel prototype | One cat, shell fur, one clipper, fur particles, sound, haptics. Throwaway quality allowed. | The owner shaves a cat on their own phone and says it feels good. If not, revisit the fur technique before building anything else. |
| 1. Cutting to order | Guard numbers, regions, order card, scoring, result screen, rotation. | A customer can be clipped to an order and scored. |
| 2. Washing | Water, foam, rinse, dirt, wet look, auto-dry. | A dirty pet can be washed by hand and cleanliness is scored. |
| 3. Mats and scissors | Mats, dematting comb, sharp and rounded scissors, face zone. | Full wash → demat → cut flow works for one cat and one dog. |
| 4. Economy | Coins, tool shop, several clippers, salon level, generated customers, save. | Tools can be earned and bought across a 30-minute session. |
| 5. Content and polish | Base bodies, 8+ breeds, sounds, menus, tutorial. | No placeholder art; a new player understands the game without help. |
| 6. Store | Ads, purchases, consent, icons, screenshots, listings, test tracks. | Builds accepted on TestFlight and Google Play closed testing. |

## Constraints

- macOS dev machine with Xcode 26.6 and Blender installed. Godot is not
  installed yet; nothing is installed before this design is approved.
- The owner tests on an **iPhone** (decided by the owner). iOS is the primary
  test platform for every phase. The owner already has an Apple Developer
  account, so device builds are signed with it and TestFlight is available
  from the first prototype.
- Audience risk: the game is declared 13+, but a store may judge a cute pet
  game to appeal to children. AdMob can be switched to child-directed settings
  if that happens; ad revenue would drop and the purchase side would matter
  more. The art direction should read "cozy simulation", not "toddler game".
- Target: 60 fps on a mid-range Android phone; shell count and layer
  resolution are the tuning knobs. With no Android device available, Android
  performance stays unverified until one is borrowed or closed testing starts;
  the Android export is kept building from Phase 1 so problems surface early.
- Store costs are the owner's: Apple Developer Program ($99/year), Google Play
  ($25 once). New personal Google Play accounts must run a closed test with
  12 testers for 14 days before production release.
- Code, identifiers and comments in English; conversation with the owner in
  Turkish. In-game text must be localisable (Turkish and English at least).

## Left to the builder

- Exact Godot 4 version (latest stable at install time) and renderer (Mobile
  vs Compatibility), decided by measuring the prototype on a device.
- How touch is converted to UV (triangle lookup with barycentric
  interpolation, or an off-screen UV render pass).
- Whether layers are painted on the CPU (Image) or GPU (SubViewport), and how
  layers are packed into texture channels.
- Shell count, layer resolution, brush sizes and falloff.
- Exact scoring weights, prices, payouts and the difficulty curve (tune by
  playing; keep them in data files).
- Save format and project folder layout.
- Whether to adapt an open-source Godot shell-fur addon or write the shader.

## Open questions (do not block Phase 0 planning)

- Whether the owner has a Google Play developer account (only needed at
  Phase 6).
- Final game name, icon and store listing languages.

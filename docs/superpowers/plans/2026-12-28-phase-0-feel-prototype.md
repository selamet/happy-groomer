# Phase 0 — Shaving Feel Prototype Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One stand-in cat on the owner's iPhone that can be shaved by dragging a finger, with shell fur, falling fur, clipper sound and haptics, so the owner can judge whether shaving feels good.

**Architecture:** A Godot 4 project. The cat's fur is a stack of shell meshes driven by one shader. A CPU-side shave mask (one byte per texel of the cat's UV layout) is painted by a brush defined in 3D space, so strokes never break at UV seams; the mask is uploaded as a texture the fur shader reads. Pure logic (texel baking, mask painting, stroke interpolation) is separate from scene code and tested headless.

**Tech Stack:** Godot 4.8 (GDScript, Mobile renderer), Blender (headless, to generate the stand-in cat), Xcode 26.6 for the iOS build.

**Spec:** `docs/superpowers/specs/2026-12-28-happy-groomer-design.md` — this plan covers only the row "0. Feel prototype" of its Phases table. Phases 1–6 each get their own plan after the owner accepts the feel.

## Global Constraints

- Godot is installed with `brew reinstall --cask godot` (4.8). Verify any engine API against the 4.8 docs before using it; do not rely on memory of older versions.
- Renderer: Mobile. Orientation: portrait. Base resolution 1080×1920, stretch mode `canvas_items`, aspect `expand`.
- Code, identifiers and comments in English. Player-facing strings go through `tr()`.
- Shaved fur shortens to a short coat, never to bare skin.
- The animal holds a static pose. No skinned animation.
- No ads, no economy, no washing, no mats, no guards, no scissors in this phase.
- Throwaway quality is allowed for scene wiring; the three logic classes (`TexelMap`, `ShaveMask`, `StrokeSampler`) are written to be kept.
- Commits: `<ID>-<type>: <description>`, types `feat|fix|core|chore|refactor|test|docs`, no AI attribution lines. Task IDs are GitHub issue numbers written as `GH-<n>` (GitHub links them automatically). Task N of this plan is issue `GH-N`: work on branch `GH-N`, commit with prefix `GH-N-`, and merge into `main` when the task's checks pass.
- Do not download third-party assets in this phase. The cat, the clipper and the sound are generated.
- Test command (referred to below as **RUN TESTS**):
  `godot --headless --path . --import && godot --headless --path . --script res://tests/run_tests.gd`
  Passing output ends with `ALL PASSED (<n> tests)` and exit code 0.

## Review Focus

1. **Fast swipe.** Touch samples arrive far apart on a quick stroke; the cut must be a continuous band, not dots. → `StrokeSampler` test, Task 4.
2. **Unreachable fur.** Texels facing straight down (belly, under paws) cannot be reached with limited pitch; they must not count toward progress or the level can never finish. → `TexelMap` test, Task 2.
3. **Finger leaves the cat and returns.** No cut may be drawn across the gap between where the finger left and where it re-entered. → `StrokeSampler` test, Task 4.
4. **Second finger.** A second touch during a stroke must not move the clipper or start a rotation. → `StrokeInput` test, Task 6.
5. **App goes to background mid-stroke.** The buzz must stop and not be stuck on when the app returns. → manual check, Task 7.

## File Structure

| File | Responsibility |
|---|---|
| `project.godot`, `.gitignore` | Project settings |
| `tests/run_tests.gd` | Headless test runner: runs every `test_*` method in `tests/test_*.gd` |
| `tools/blender/make_proto_cat.py` | Generates the stand-in cat with a non-overlapping UV unwrap |
| `assets/models/proto_cat.glb` | Output of the script above (committed) |
| `src/grooming/texel_map.gd` | Bakes "which texel sits where on the body" and answers sphere queries |
| `src/grooming/shave_mask.gd` | Fur-length mask: paint, progress, texture |
| `src/grooming/stroke_sampler.gd` | Turns sparse touch hits into evenly spaced brush points |
| `src/grooming/fur_shell.gdshader` | Shell fur shader |
| `src/grooming/fur_body.gd` | Builds the shell stack and collision for a mesh |
| `src/grooming/stroke_input.gd` | Touch → shave strokes or rotation |
| `src/grooming/clipper_feedback.gd` | Fur particles, haptics, generated buzz sound, clipper prop |
| `src/proto/proto_level.gd`, `scenes/proto_level.tscn` | Wires everything; HUD; completion |
| `src/debug/demo_shot.gd` | Scripted stroke + screenshot for visual checks without a phone |
| `export_presets.cfg` | iOS export preset |

---

### Task 1: Project skeleton and test runner

**Files:**
- Create: `project.godot`, `.gitignore`, `tests/run_tests.gd`, `tests/test_smoke.gd`

**Interfaces:**
- Produces: the **RUN TESTS** command. A test file is a script `extends RefCounted` whose methods named `test_*` take no arguments and call `assert_true(cond: bool, msg: String)` / `assert_eq(a, b, msg: String)` / `assert_near(a: float, b: float, eps: float, msg: String)` inherited from `tests/test_case.gd` (`class_name TestCase`).

- [ ] **Step 1:** Create branch `GH-1`. Run `brew reinstall --cask godot`; confirm `godot --version` prints `4.8`.
- [ ] **Step 2:** Write `project.godot` with the Global Constraints settings, app name `Happy Groomer`, main scene `res://scenes/proto_level.tscn`. `.gitignore`: `.godot/`, `build/`, `*.import` is NOT ignored.
- [ ] **Step 3:** Write `tests/test_case.gd` (assert helpers that record failures) and `tests/test_smoke.gd` with `test_truth()` asserting `assert_eq(1 + 1, 2, "math")`.
- [ ] **Step 4:** Write `tests/run_tests.gd` (`extends SceneTree`): load each `res://tests/test_*.gd`, run each `test_*` method, print `PASS`/`FAIL name: msg`, then `ALL PASSED (<n> tests)` and `quit(0)`, or `<k> FAILED` and `quit(1)`.
- [ ] **Step 5:** RUN TESTS → `ALL PASSED (1 tests)`. Temporarily change the smoke assertion to `3`; confirm exit code 1; revert.
- [ ] **Step 6:** Commit `GH-1-chore: scaffold godot project and headless test runner`.

### Task 2: TexelMap

**Files:**
- Create: `src/grooming/texel_map.gd`, `tests/test_texel_map.gd`

**Interfaces:**
- Produces:
  - `class_name TexelMap extends RefCounted`
  - `static func bake(mesh: ArrayMesh, size: int, surface: int = 0) -> TexelMap`
  - `var size: int`
  - `var texel_index: PackedInt32Array` — for each covered texel, `y * size + x`
  - `var positions: PackedVector3Array` — mesh-local position of each covered texel
  - `var countable: PackedByteArray` — 1 if the texel counts toward progress
  - `func query_sphere(center: Vector3, radius: float) -> PackedInt32Array` — indices into the arrays above

Behaviour to implement: rasterise every triangle into the `size × size` UV grid, storing the interpolated position and normal per texel; a texel is `countable` unless its normal's `y` is below `-0.5`. Bucket covered texels into a uniform 3D grid (cell = 0.05 mesh units) for `query_sphere`.

- [ ] **Step 1: Write failing tests** using a helper that builds a one-quad `ArrayMesh` (two triangles, corners at `(0,0,0) (1,0,0) (1,0,1) (0,0,1)`, UVs covering the full 0–1 square, normal up):

```gdscript
func test_full_quad_covers_every_texel():
    var m := TexelMap.bake(_quad(Vector3.UP), 16)
    assert_eq(m.texel_index.size(), 256, "all texels covered")

func test_position_matches_uv():
    var m := TexelMap.bake(_quad(Vector3.UP), 16)
    var i := m.texel_index.find(8 * 16 + 8)
    assert_near(m.positions[i].x, 8.5 / 16.0, 0.04, "x from u")
    assert_near(m.positions[i].z, 8.5 / 16.0, 0.04, "z from v")

func test_query_sphere_returns_only_nearby():
    var m := TexelMap.bake(_quad(Vector3.UP), 32)
    var hits := m.query_sphere(Vector3(0.5, 0, 0.5), 0.1)
    assert_true(hits.size() > 0, "found some")
    for i in hits:
        assert_true(m.positions[i].distance_to(Vector3(0.5, 0, 0.5)) <= 0.1, "inside radius")

func test_downward_faces_not_countable():   # Review Focus 2
    var m := TexelMap.bake(_quad(Vector3.DOWN), 16)
    assert_eq(m.countable.count(1), 0, "belly excluded from progress")

func test_half_covered_uv_leaves_rest_uncovered():
    var m := TexelMap.bake(_quad(Vector3.UP, 0.5), 16)   # UVs span 0–0.5
    assert_true(m.texel_index.size() <= 81, "only the used quarter")
```

- [ ] **Step 2:** RUN TESTS → fails with `TexelMap` not found.
- [ ] **Step 3:** Implement `TexelMap` as specified.
- [ ] **Step 4:** RUN TESTS → all pass.
- [ ] **Step 5:** Commit `GH-2-feat: add texel map baking and sphere query`.

### Task 3: ShaveMask

**Files:**
- Create: `src/grooming/shave_mask.gd`, `tests/test_shave_mask.gd`

**Interfaces:**
- Consumes: `TexelMap` (Task 2).
- Produces:
  - `class_name ShaveMask extends RefCounted`
  - `func _init(map: TexelMap)` — every texel starts at 255 (full fur)
  - `func paint(center: Vector3, radius: float) -> int` — lowers texels inside the sphere toward 0 with a soft edge (full cut inside `0.6 * radius`, smooth falloff to the rim; a texel's value only ever decreases); returns how many countable texels newly crossed below `SHAVED_BELOW`
  - `const SHAVED_BELOW := 128`
  - `func progress() -> float` — shaved countable texels / countable texels, kept as a running count (no full rescan); `1.0` if there are no countable texels
  - `func clear_remaining() -> void` — sets every texel to 0, progress becomes 1.0
  - `func flush() -> void` — uploads changes to `texture` if anything changed since the last flush
  - `var texture: ImageTexture` — `Image.FORMAT_L8`, `size × size`
  - `func value_at(texel: int) -> int` — for tests

- [ ] **Step 1: Write failing tests** (quad map from Task 2, size 32):

```gdscript
func test_starts_unshaved():
    assert_eq(_mask().progress(), 0.0, "nothing shaved")

func test_paint_shaves_inside_radius_only():
    var mask := _mask()
    var newly := mask.paint(Vector3(0.5, 0, 0.5), 0.2)
    assert_true(newly > 0, "something shaved")
    assert_true(mask.progress() > 0.05 and mask.progress() < 0.2, "about a disc of r=0.2 on a unit quad")
    assert_eq(mask.value_at(0), 255, "far corner untouched")

func test_repainting_same_spot_adds_nothing():
    var mask := _mask()
    mask.paint(Vector3(0.5, 0, 0.5), 0.2)
    assert_eq(mask.paint(Vector3(0.5, 0, 0.5), 0.2), 0, "idempotent")

func test_soft_edge_never_raises_values():
    var mask := _mask()
    mask.paint(Vector3(0.5, 0, 0.5), 0.2)
    var before := mask.value_at(16 * 32 + 16)
    mask.paint(Vector3(0.68, 0, 0.5), 0.2)      # rim passes over the centre
    assert_true(mask.value_at(16 * 32 + 16) <= before, "only decreases")

func test_clear_remaining_completes():
    var mask := _mask()
    mask.clear_remaining()
    assert_eq(mask.progress(), 1.0, "done")

func test_no_countable_texels_is_complete():
    assert_eq(ShaveMask.new(TexelMap.bake(_quad(Vector3.DOWN), 16)).progress(), 1.0, "nothing to do")
```

- [ ] **Step 2:** RUN TESTS → fails with `ShaveMask` not found.
- [ ] **Step 3:** Implement `ShaveMask`.
- [ ] **Step 4:** RUN TESTS → all pass.
- [ ] **Step 5:** Commit `GH-3-feat: add shave mask with 3d brush and progress`.

### Task 4: StrokeSampler

**Files:**
- Create: `src/grooming/stroke_sampler.gd`, `tests/test_stroke_sampler.gd`

**Interfaces:**
- Produces:
  - `class_name StrokeSampler extends RefCounted`
  - `func _init(spacing: float)` — maximum distance between emitted brush points
  - `func add_hit(position: Vector3) -> PackedVector3Array` — returns the brush points to paint for this hit: just `position` for the first hit of a stroke, otherwise points from the previous hit (exclusive) to this one (inclusive), no more than `spacing` apart
  - `func break_stroke() -> void` — the next `add_hit` starts a new stroke (used when the finger leaves the cat or lifts)

- [ ] **Step 1: Write failing tests:**

```gdscript
func test_first_hit_returns_itself():
    var s := StrokeSampler.new(0.05)
    assert_eq(s.add_hit(Vector3(1, 0, 0)).size(), 1, "single point")

func test_fast_swipe_is_filled():                      # Review Focus 1
    var s := StrokeSampler.new(0.05)
    s.add_hit(Vector3.ZERO)
    var pts := s.add_hit(Vector3(0.5, 0, 0))
    assert_eq(pts.size(), 10, "0.5 / 0.05")
    assert_near(pts[pts.size() - 1].x, 0.5, 0.0001, "ends at the hit")
    for i in range(1, pts.size()):
        assert_true(pts[i].distance_to(pts[i - 1]) <= 0.0501, "no gaps")

func test_break_prevents_bridging():                   # Review Focus 3
    var s := StrokeSampler.new(0.05)
    s.add_hit(Vector3.ZERO)
    s.break_stroke()
    assert_eq(s.add_hit(Vector3(0.5, 0, 0)).size(), 1, "no line across the gap")
```

- [ ] **Step 2:** RUN TESTS → fails. **Step 3:** Implement. **Step 4:** RUN TESTS → pass.
- [ ] **Step 5:** Commit `GH-4-feat: add stroke sampler for gap-free cuts`.

### Task 5: Stand-in cat and shell fur

**Files:**
- Create: `tools/blender/make_proto_cat.py`, `assets/models/proto_cat.glb`, `src/grooming/fur_shell.gdshader`, `src/grooming/fur_body.gd`, `src/debug/demo_shot.gd`, `scenes/proto_level.tscn`, `src/proto/proto_level.gd`, `tests/test_proto_cat.gd`

**Interfaces:**
- Consumes: `TexelMap`, `ShaveMask`.
- Produces:
  - `class_name FurBody extends Node3D`
  - `@export var mesh: ArrayMesh`, `@export var shell_count := 16`, `@export var fur_length := 0.12`, `@export var short_length := 0.012`, `@export var fur_color: Color`, `@export var mask_size := 256`
  - `var mask: ShaveMask` (created in `_ready`)
  - `func shave_at(world_position: Vector3, world_radius: float) -> int` — converts to mesh-local space, paints, returns newly shaved texel count
  - Children created in `_ready`: one skin `MeshInstance3D`, `shell_count` shell `MeshInstance3D`s, one `StaticBody3D` with a trimesh collision shape on physics layer 1
  - Shader uniforms: `mask_tex`, `fur_length`, `short_length`, `fur_color`, `tip_color`, `density`; per-instance uniform `shell_t` (0–1)
  - `demo_shot.gd`: when the game is started with user args `-- --demo-shot=<png path>`, waits 30 frames, shaves a diagonal stroke across the cat via `FurBody.shave_at`, waits 10 frames, saves the viewport to the PNG and quits

Cat generation (`make_proto_cat.py`, run with `/Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/make_proto_cat.py`): rounded body, head, two ears, four short legs, tail, joined into one mesh with smoothed joins, about 1 unit long, under 4,000 triangles, origin at the feet, Smart UV Project with island margin 0.02, exported as glTF binary with normals and UVs. Eyes and nose are separate small dark meshes in the same file (object names `Eye_L`, `Eye_R`, `Nose`); the body object is named `Body`.

Shader behaviour: each shell is pushed out along the normal by `shell_t × mix(short_length, fur_length, mask)`; a strand pattern from hashed UV cells discards fragments so strands thin toward the tip; colour goes from a darker root to `tip_color`. Shells render with cull disabled and depth write on.

- [ ] **Step 1:** Write `tests/test_proto_cat.gd`:

```gdscript
func test_cat_mesh_is_usable():
    var scene: PackedScene = load("res://assets/models/proto_cat.glb")
    var body: MeshInstance3D = scene.instantiate().find_child("Body")
    assert_true(body != null, "Body object exists")
    var arrays := body.mesh.surface_get_arrays(0)
    assert_true(arrays[Mesh.ARRAY_TEX_UV] != null, "has UVs")
    assert_true(arrays[Mesh.ARRAY_INDEX].size() / 3 < 4000, "triangle budget")

func test_cat_uvs_do_not_overlap():
    var body: MeshInstance3D = load("res://assets/models/proto_cat.glb").instantiate().find_child("Body")
    var map := TexelMap.bake(body.mesh, 128)
    assert_true(map.texel_index.size() > 128 * 128 * 0.35, "unwrap uses the texture")
    assert_true(TexelMap.overlap_count(body.mesh, 128) < 128 * 128 * 0.02, "under 2% of texels claimed by two distant places")
```

  Add `static func overlap_count(mesh: ArrayMesh, size: int) -> int` to `TexelMap`: texels written by two triangles whose positions differ by more than 0.1 units.
- [ ] **Step 2:** RUN TESTS → fails (no glb). Write the Blender script, run it, RUN TESTS → pass.
- [ ] **Step 3:** Write the shader and `FurBody`; build `proto_level.tscn` (cat on a simple table, one directional light, soft ambient, camera framing the cat in portrait) and `demo_shot.gd`.
- [ ] **Step 4: Visual check.** Run `godot --path . -- --demo-shot=<scratchpad>/fur.png`, open the PNG. Pass when: the cat reads as furry (visible strands at the silhouette), the diagonal stroke shows a clean short-coat band with soft edges, and there is no stripe or break where the stroke crosses a UV seam. Iterate on shader values until it passes.
- [ ] **Step 5:** Commit `GH-5-feat: add stand-in cat and shell fur with shave mask`.

### Task 6: Touch input — shave and rotate

**Files:**
- Create: `src/grooming/stroke_input.gd`, `tests/test_stroke_input.gd`
- Modify: `scenes/proto_level.tscn`, `src/proto/proto_level.gd`

**Interfaces:**
- Consumes: `FurBody.shave_at`, `StrokeSampler`.
- Produces:
  - `class_name StrokeInput extends Node`
  - `signal shaved(world_position: Vector3, newly_shaved: int)`
  - `signal stroke_started`, `signal stroke_ended`
  - `@export var brush_radius := 0.07`, `@export var rotate_speed := 0.4` (degrees per pixel), `@export var pitch_limit := 25.0`
  - `func decide_mode(started_on_body: bool) -> int` returning `Mode.SHAVE` or `Mode.ROTATE`
  - `func accepts_touch(index: int) -> bool` — true only for the touch that started the current gesture, or any touch when no gesture is active
  - `func begin_gesture(index: int, started_on_body: bool) -> void`, `func end_gesture(index: int) -> void` — called from the input handler; `end_gesture` for a non-owning index does nothing

Rules: a drag that starts on the cat shaves; a drag that starts off the cat rotates the cat's pivot (yaw free, pitch clamped to ±`pitch_limit`). While shaving, each move ray-casts from the camera through the touch point against physics layer 1; a hit feeds `StrokeSampler` and each returned point is painted with `brush_radius`; a miss calls `break_stroke()`. Mouse input is treated as touch index 0 so it works on desktop. `mask.flush()` is called once per frame.

- [ ] **Step 1: Write failing tests:**

```gdscript
func test_mode_from_start_point():
    var s := StrokeInput.new()
    assert_eq(s.decide_mode(true), StrokeInput.Mode.SHAVE, "on body")
    assert_eq(s.decide_mode(false), StrokeInput.Mode.ROTATE, "off body")

func test_second_finger_is_ignored():                  # Review Focus 4
    var s := StrokeInput.new()
    assert_true(s.accepts_touch(0), "first finger starts")
    s.begin_gesture(0, true)
    assert_true(not s.accepts_touch(1), "second finger ignored")
    s.end_gesture(0)
    assert_true(s.accepts_touch(1), "free again")
```

- [ ] **Step 2:** RUN TESTS → fails. **Step 3:** Implement and wire into the scene. **Step 4:** RUN TESTS → pass.
- [ ] **Step 5: Manual check on desktop.** Run `godot --path .`; with the mouse: dragging on the cat cuts a continuous band; dragging on the background turns the cat; pitch stops at the limit.
- [ ] **Step 6:** Commit `GH-6-feat: add touch shaving and rotation`.

### Task 7: Feedback, HUD and completion

**Files:**
- Create: `src/grooming/clipper_feedback.gd`
- Modify: `scenes/proto_level.tscn`, `src/proto/proto_level.gd`, `src/debug/demo_shot.gd`

**Interfaces:**
- Consumes: `StrokeInput` signals, `FurBody.mask.progress()`, `ShaveMask.clear_remaining()`.
- Produces: `class_name ClipperFeedback extends Node3D` with `func on_shaved(world_position: Vector3, newly_shaved: int)`, `func on_stroke_started()`, `func on_stroke_ended()`.

Behaviour:
- **Particles:** a `CPUParticles3D` burst at the hit point, amount proportional to `newly_shaved` (none when 0), in `fur_color`, small flat clumps that fall under gravity and fade in about 1.2 s.
- **Clipper prop:** a small box-shaped clipper that sits at the hit point, aligned to the surface normal, visible only during a stroke.
- **Sound:** an `AudioStreamGenerator` buzz (about 120 Hz with harmonics and a little noise) that plays only during a stroke; pitch and volume dip slightly while `newly_shaved > 0` so cutting sounds loaded.
- **Haptics:** `Input.vibrate_handheld` with a short pulse while cutting, at most once every 80 ms, none when `newly_shaved == 0`.
- **HUD:** progress bar and percentage at the top. When `progress() >= 0.95`: `clear_remaining()`, a burst of particles over the whole cat, the cat bounces once, a `tr("All clean!")` label and a `tr("Again")` button that resets the mask to full fur.
- **Backgrounding:** on `NOTIFICATION_APPLICATION_FOCUS_OUT` / `PAUSED`, end the stroke and stop the buzz.

- [ ] **Step 1:** Implement and wire.
- [ ] **Step 2:** Extend `demo_shot.gd` with `--demo-finish`: shave to completion by script and save a PNG of the completed state. Run both demo shots; pass when the mid-stroke shot shows fur clumps in the air near the stroke and the finish shot shows a fully short-coated cat with the label and button readable.
- [ ] **Step 3: Manual check on desktop.** Buzz starts and stops with the stroke; switching to another app mid-stroke silences it and it stays silent on return (Review Focus 5); "Again" restores the fur.
- [ ] **Step 4:** RUN TESTS → all pass. Commit `GH-7-feat: add shaving feedback, hud and completion`.

### Task 8: iPhone build and feel check

**Files:**
- Create: `export_presets.cfg`, `docs/phase-0-feel-notes.md`

- [ ] **Step 1:** Install the Godot 4.8 export templates (the editor's "Manage Export Templates" download, or the matching `.tpz` from the official Godot release page).
- [ ] **Step 2:** Ask the owner for the bundle identifier to use (suggest `com.<their-domain>.happygroomer`) and confirm which signing team to use. Write the iOS preset with those values.
- [ ] **Step 3:** `godot --headless --path . --export-debug "iOS" build/ios/HappyGroomer.xcodeproj`, then build and install on the owner's connected iPhone with Xcode. Expected: the app launches to the cat.
- [ ] **Step 4:** Measure on the phone with Godot's on-screen FPS: 60 fps while shaving continuously. If below, lower `shell_count` first, then `mask_size`, and note the values that hold 60.
- [ ] **Step 5: Owner feel check.** The owner shaves the cat a few times. Record in `docs/phase-0-feel-notes.md`: the device, fps, final tuning values, and the owner's verdict and comments in their own words.
- [ ] **Step 6:** Commit `GH-8-chore: add ios export preset and phase 0 feel notes`.

**Phase 0 is done when** the owner says the shaving feels good, or says what is wrong with it. In the second case the notes decide the next move (tune, change the fur technique, or reconsider 2D) before any Phase 1 plan is written.

# Character movement

Press **Tab** to switch between the 39 rigged models in the local installation. All 39 characters (including Special Week) load a unified 24-action movement library under `art/characters/motions/`, retargeted from their own generated body rigs. [New-character movement guide](new-character-movement.md)

| Input | Movement |
| --- | --- |
| WASD | Jog relative to the camera. |
| Alt + WASD | Walk. |
| Shift + WASD | Hold Shift to run while exploring. |
| Hold right mouse while running | In exploration and solo practice, accelerate toward 5.1 m/s. In the two-lap meet, push toward the current strategy cap. |
| C / Z | Hold C to squat, or Z to get down on the ground. Release to rise when there is room. |
| Space | Jump and, with a second press in the air, jump again. |
| F | Face a wall, low ledge or trunk and grab it. Press again to release. |
| WASD on a wall | Climb in four directions. Hold W at a clear top to pull up. Face out from a ledge and press F to climb down. |
| W / S on a tree | Climb up or down. Release the directional key to pause. |
| G near the track start stripe | Start or cancel a timed lap. Movement starts after the three-second countdown. |
| R | Return to the gate. |

Approach a narrow barrier at a jog or run to vault it automatically. The controller limits a vault to barriers between 0.28 and 0.83 m high with a walkable landing and clearance across the capsule's path. Use the amphitheatre stairs for both stair gaits, the low barrier to their east for a vault, and the trunks lining the entrance avenue for tree climbing.

## UniMate animation

### Unified roster libraries

The reference-label batch produced 858 takes across all 39 rigged characters (including Special Week). The unified packer (`game/tools/build-character-motions.gd`) verifies each take’s provenance and retargets 24 actions from 22 takes for each display rig into `art/characters/motions/<slug>.res`. Jump and landing share a take, and wall descent reverses the ascent. The library supplies the pose for ground gaits, stance changes, jumps, stairs, wall and ladder traversal, vaulting and kicking. The capsule, terrain contacts and traversal targets still determine where the character moves. Shift selects run in exploration. Races select it automatically. Accelerating beyond the base pace blends the longer sprint into the same stride.

### From run to sprint

Holding the right mouse button raises the target from the character’s base run to **5.1 m/s** in two seconds on level ground in exploration and solo practice. Release to ease back in up to 0.75 s. The [two-lap meet](running-meet.md#racing-controls) sets its own caps. All three modes use the distance the capsule actually covered to drive the legs.

Each character has a measured base speed and two full stride lengths. Each length equals the native speed times the period of its take. The shared [stride controller](../game/runner/pose/stride-blend.gd) assigns 80% of the extra speed to increasing reach, up to the recorded sprint stride. The rest increases step frequency.

```
extra    = clamp(0.80 × (speed / base_speed − 1) × run_length, 0, sprint_length − run_length)
mix      = extra / (sprint_length − run_length)
phase   += horizontal_distance / (run_length + extra)
```

If the sprint is absent or shorter, the controller keeps the base stride. The pose adds up to 8° of forward pitch and counter-rotates the neck to keep the gaze ahead. The ordinary run keeps its original 16-frame interval at 30 fps. Input, acceleration, collision and race limits remain independent of animation playback.

| Local measurement at 60 Hz | Ordinary run | Full acceleration |
| --- | ---: | ---: |
| Special Week speed | 3.73 m/s | 5.10 m/s |
| Distance per full left–right stride | 1.99 m | 2.57 m |
| Peak fore–aft ankle separation | 0.795 m | 0.895 m |
| Mean hip-to-neck angle from vertical | 15.4° | 26.3° |

### Phase and transitions

[Ground playback](../game/runner/pose/ground-playback.gd) chooses the clock for locomotion, turns, stance changes and flight. [Clip sampling](../game/runner/pose/runner-clip.gd) applies the following source phase offsets to the shared foot cycle. The run window is selected per bake. Use its packed report when checking alignment.

| Take | Local source frames at 30 fps | Phase offset |
| --- | --- | ---: |
| Walk | 3–44 | −0.15 |
| Jog | 1–31 | +0.18 |
| Run | 35–51 | +0.18 |
| Sprint | 20–39 | +0.93 |

A run frame pairs with a sprint frame three quarters of a cycle ahead, putting the same leg forward. Both gaits advance through a 0.19 s transition. Interrupting a fade starts from the mixed pose. The packer already removes forward travel from run. For walk, jog and sprint, the sampler subtracts horizontal travel separately from both sides of the seam **before** mixing poses. This prevents a previous clip’s metres of root travel from becoming a one-frame displacement on entry to run.

Most joins span two source frames per side. Where a cropped take lacks the neighbouring samples, the sampler fades out the endpoint difference while continuing to move. Idle uses up to six neighbouring frames and keeps frames 8–37 at 30 fps (0.967 s). Source frame counts and file hashes stay unchanged. [Generation and retargeting](new-character-movement.md#4-generate-the-movement-candidates-with-unimate)

## Controller and contacts

The runner owns the capsule and input. The `pose/` scripts fit the display rig and sample its clips. The `traversal/` scripts probe walls, ledges and barriers and compute climbing and vault targets. The campus scene connects the runner to the timed lap. The movement suite supplies its own ladder and ball for contact checks. [Code map](project-structure.md) · [Playable scene](../game/campus/campus-walk.tscn)

- `runner-control.gd` tracks the speed ramp, brakes into sharp turns and selects the visual gait with hysteresis. On stairs the stride covers at least two treads and lengthens with speed to avoid racing through the steps. Wall and ladder poses keep their generated periods at steady speed. The contact targets follow actual travel.
- **Squat and prone.** The reference squat reaches the gameplay depth near frame 30. The solver lowers the pelvis by 40% of the hip-to-ankle span, shifts it back and guides both knees over planted shoes. A moving crouch takes shorter alternating steps and moves the arms for balance. Lowering takes 0.35 s per stage and rising takes 0.40 s. During a transition the solver checks the ankle and toe against the floor after blending, including a crouch entered at full sprint. Going prone and rising use a common leg path, with hand support, through the same clearance-checked squat.
- **Climb and pull-up.** A diagonal hand and foot pair moves while the other pair holds. Wall and trunk contacts advance with each 0.43 m of signed travel per cycle. Stopping freezes the reach and reversing retraces it. Hand height follows each rig’s shoulders. Knee and elbow bend directions rotate with the limb to avoid flipping. At a ledge, the leading boot goes over first. The hips transfer over the lip as the hands release.
- `runner.gd` distinguishes repeated risers from isolated curbs by sampling floor heights along the requested heading. Input still selects the pace on stairs. Grade reduces the requested horizontal speed by up to 22% uphill and 17% downhill. On a measured descent, the downward sweep checks for a tread under the capsule center and under its rear half within the configured floor snap range. A deeper drop enters flight. The model and camera ease across individual treads, and the pose solver limits ankle and toe travel as feet change treads. `practice-lap.gd` tracks countdown and lap progress on the primary dirt oval.
- `runner-pose.gd` fits world-space hand and foot targets to the floor, trunk, wall plane, ledge edge, stairs, or ladder rungs. During a kick, the generated swing reaches for the ball. The game applies the impulse when the foot is within range during the strike.
- During a sharp turn, the lower shoe supplies the initial push-off, its anchor releases as the pelvis rotates, and the other shoe follows the new heading.
- On walls and trunks, contact probes look ahead of both ends of the capsule. A wall-backed projection up to 24 cm deep can move the climber outward and then back toward the supporting face. Capsule sweeps still enforce solid overhangs and unsupported edges. At a ledge, the roster pose can bring the shoulders toward the handhold when the authored pose would put it beyond the rig’s arm reach.
- A jump advances from the source frame marked as takeoff, then blends into its landing window. Brief drops use the landing-ready posture. During flight the driving knee and opposite arm lead a running jump. Both elbows open and the hands spread as vertical speed turns downward. The thumbs rotate with the forearms, and the arms blend back to the landing pose over 0.15 seconds.
- On level ground, steady walk plays the approved body rotations and pelvis motion. The capsule supplies the stride’s net travel while the pelvis keeps its movement within each stride. A bounded horizontal pelvis correction follows the lowest supported shoe during walk and jog. Terrain changes also limit the world-space travel of each ankle to keep a change in ray height from snapping the foot.
- `runner-tail.gd` drives each character’s native three-joint tail chain (`Tail_Ctrl`, `Sp_Hi_Tail0_B_02`, `Sp_Hi_Tail0_B_04`). Each joint follows the stride with a little more delay toward the tip. Side-to-side swing grows from walk to jog to run, and eases in or out with the achieved pace.
- `runner-skirt.gd` adjusts the 10-panel skirt skeleton after body and foot IK to keep cloth clear of thighs and passing hands, and optionally layers per-character curves from `art/characters/skirts/<slug>.json`.
- The Tab picker loads the display rig and matching `.res` movement library from `art/characters/`. It puts the character in a relaxed pose before the first physics tick. Rigs without a library use procedural posing.

## Adding another action

For a stationary football pass or strike, follow [ball-kick.gd](../game/runner/actions/ball-kick.gd). A [timed action](../game/runner/actions/timed-action.gd) owns one activation, normalized progress, and an optional single contact. The action checks target eligibility, calls the pose solver, then tests the **displayed** toe against the ball before applying an impulse. Losing the target, changing character, entering traversal or resetting cancels the action. The test fixture provides the ball.

1. Select and bake the take, mark its window and contact phase, and verify all body tracks using the [new-character guide](new-character-movement.md).
2. Extend `timed-action.gd` and supply the duration, strike phase and window width. Put the target checks and the effect in that action, and bind its input in `Runner._update_action`.
3. Test missed contact, cancellation, replay and exactly one impulse. For a moving dribble, keep the locomotion clock running and layer the striking limb over it. The current full-body action deliberately stops travel.

## Verification

Run `godot --headless --path . --fixed-fps 60 --script res://game/tests/runner/check-runner-movement.gd`. It covers ordinary running during a timed lap, the right-mouse ramp and release, stairs, stance clearance, jump buffering, double jump, ladder, wall traversal, pull-up, tree climb, vaults, and ball contact. With an installed model and 24-action motion library, it also checks the generation provenance, all 24 body tracks, the approved level walk, increasing tail swing across gaits, source periods, loop boundaries, steady gait cadence, and hand alignment at idle, hand height during a walking jump, 180° reversals, walk and jog crossings of an isolated curb, a separate raised window sill, and grounded foot continuity on a ten-riser west academy flight. Running regressions measure sustained speed and both toes on the same stairs, and track elbow motion, wrist alignment and palm rotation during ordinary and double jumps. Append `-- --proxy` to exercise traversal without a local skin. [Campus regression commands](../README.md#run-the-gameplay-checks)

For a normal-speed side view, run `godot --path . --fixed-fps 60 --script res://game/tools/review-movement.gd -- special-week`. Substitute another installed slug to replay the same input sequence on its rig. The tool exits after the pull-up. Add `--write-movie /tmp/movement.avi` before `--script` to record it locally.

The [climb check](../game/tests/runner/check-climb-contacts.gd) exercises ascent, a pause, descent, both lateral directions and a pull-up. With `-- --full` it checks each installed rig’s knees, ankles, elbows and wrists at 60 Hz. Wall wrist errors compare against the intended wrist target 26 mm below the grip, after entry and before the mantle.

The character-switching check covers the 39 local models and the proxy. The roster check verifies all 24 actions per library, each character’s base gait speeds, crouch foot placement, rapid gait changes, and the shared top speed, actual stride, ankle separation and forward lean across three boosted run cycles. It repeats the run with the slowest base pace in a timed lap. The movement suite checks idle playback through three loop boundaries at the source cadence and measures the largest movement between ticks on the display rig. [Roster verification commands](project-structure.md#regression-checks)

## Earlier reference measurements

The local reference files and provenance live under `design/umamu-motion-reference/`. The captures inform cadence, pose and contact. The table records the earlier procedural pass and its motion-capture references.

| Reference | Observation | Earlier setting |
| --- | --- | --- |
| 100STYLE `Neutral_FW` | Selected steady cycles gave a median 1.37 s per stride. The toe was low and nearly stationary for about 52% of a cycle. | Walk at 1.35 m/s, with a 1.04 s stride, 60% stance and a 1.5° forward torso angle. |
| 100STYLE `Neutral_FR` | Selected steady cycles were about 0.80 s per stride, with a 40% low-speed toe interval. | Jog at 3.0 m/s, with a 0.64 s stride, 36% stance and a 9° forward torso angle. |
| LaFAN1 `sprint1_subject2` and `sprint1_subject4` (noncommercial reference), plus the World Athletics women's 100 m report | Faster capture segments gave about 0.53–0.60 s per stride. The report distinguishes ground-contact and flight time at race speed. | Sprint at 6.2 m/s, with a 0.48 s stride, 25% stance and a 30° forward torso angle. |
| ACCAD `Female1_A07_Crouch` and `Female1_C26_RunToCrouch` | Pelvis height dropped by about 30% in the crouch trial. The running transition lowers the body through the knees and hips. | Lower the pelvis by 0.285 m, move it back over the planted feet, and shorten the collision capsule to 1.22 m. |
| ACCAD `Female1_B09_WalkTurnLeft90` and `Female1_B12_WalkTurnRight90` | In the left-turn example the head crossed 35° about 0.10 s before the hips. In the right-turn example the head followed the hips. | Let the head and chest show a modest steering cue. The pelvis follows actual travel, and the foot contacts stay in world space. |
| CMU `13_33`, `14_33`, and `16_01` | The ladder trials show alternating reaches and weight transfers. The jump shows loading, extension, flight and absorption at landing. | Place limbs on the actual rungs. Start the jump with a 75 ms load and use vertical velocity and floor contact for the airborne and landing poses. |

Stride means one full left–right cycle. Gait estimates use native BVH frame times and forward kinematics. Contact was estimated from low height and low world speed of the toe, so it can miss the beginning of heel contact and the end of toe-off. Controller speeds and stance windows are gameplay settings chosen with those observations. [100STYLE](https://www.ianxmason.com/100style/) · [ACCAD](https://accad.ohio-state.edu/research/motion-lab/mocap-system-and-data) · [CMU](https://mocap.cs.cmu.edu/) · [LaFAN1](https://github.com/ubisoft/ubisoft-laforge-animation-dataset) · [World Athletics](https://worldathletics.org/about-iaaf/documents/research-centre)

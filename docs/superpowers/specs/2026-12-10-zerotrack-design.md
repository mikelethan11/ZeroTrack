# ZeroTrack product and telemetry spec

ZeroTrack helps indoor rental-kart drivers see where they gained or lost time and how their driving line changed. A beginner should be able to learn something from the track overlay and one sentence. A driver who wants to dig in should be able to inspect the acceleration and speed estimates behind it.

K1 Speed Carlsbad is the first validation venue. The standard setup is one phone in a snug pocket, with GPS off and no extra hardware. The driver taps Record before the kart moves, pockets the phone while standing, sits, and leaves it in the pocket for the run. Post-session analysis produces the results.

## Recording and track setup

- Record raw accelerometer and gyroscope at the highest sustainable rates the device and operating system deliver with the screen locked. Preserve sensor timestamps, units, axes, gaps, clipping and device metadata. Batch local writes and recover usable samples if recording is interrupted. Assess rate and continuity before trading away any data for battery life.
- Keep the standing, pocketing and seating samples, then identify a settled, stationary interval before driving when available. Estimate vertical and gyro bias there. Estimate the phone-to-kart forward axis from reliable motion and map direction. Detect orientation changes and reduce confidence or split the fit where the phone moves.
- Store a versioned top-down track layout with barriers, direction, pit path and a start/finish segment. Start from the published venue image if usable. A planar perspective image can be rectified with sufficient known correspondences. A stylized image may need a traced or independently checked layout. Keep image coordinates and physical scale distinct until validated.
- Mark start/finish once on the map and reuse it for that layout and direction. Count successive crossings in the correct direction after progressing around the course. Treat out-laps, in-laps and interrupted laps as partial, and handle nearby parallel sections without double counting.

## Trajectory, speed and uncertainty

- Develop an inertial baseline with stationary updates at confirmed stops. Compare it against an offline factor-graph smoother that estimates trajectory, velocity, heading and slowly varying sensor biases across the run. Use measured timing, track geometry and turn order with confidence weights. Preserve genuine line differences across laps.
- Where Carlsbad pit geometry and session notes support it, constrain the stationary start and end to a common pit line while allowing different positions along that line. Use barriers to bound the kart footprint. For a run with a credible incidental brush, test a soft constraint that the bumper approaches a barrier somewhere in the plausible interval. A precise time or side makes this stronger when available. Test this against a fit without the contact constraint and keep it only if it helps on independent landmarks. Ordinary runs need no contact.
- Estimate a shared map scale and session alignment using the available geometry and inertial cues. A fit that reaches a barrier can narrow relative scale and position. Independently check metric scale with a known length or reliable reference before publishing precise distances and speed claims.
- Fuse forward acceleration with stops and reliable speed anchors. In a low-slip turn, sideways acceleration divided by yaw rate gives a speed cue even when longitudinal acceleration is present. Weight it down when yaw is near zero, orientation is uncertain or the kart may be sliding. Where the fitted path and heading are well supported, compare the resulting speed against independently timed distances. Carry uncertainty through the fit.
- Make uncertainty visible in the overlay. Where multiple lateral positions explain the data, show a band and omit claims more precise than the estimate. Evaluate lateral accuracy independently of lap timing and visual plausibility.

## Lap comparison

- Let the driver choose two distinct laps from the same layout version, including different sessions. Show only their traces in comparison mode, with color and line styles that stay consistent. Tap a marked corner on the full track to open its close-up.
- Show the overall difference and which lap was faster through the selected section, with a simple time delta. Where supported, describe a visual difference in entry, apex or exit. Treat speed and time associations as observations because traffic, a different kart or a lift can change the result.
- In Advanced telemetry, link a corner scrubber to both track markers and both samples on a G–G diagram. Label lateral, signed longitudinal and combined acceleration. Compare laps at equivalent progress through the section. Show the source and confidence of the grip reference and keep faster section time distinct from higher combined loading.

## Observed grip and sideslip

- Build an observed G–G envelope from repeatable high-load samples grouped by direction in the acceleration plane. Preserve sparse regions. Build a session reference first and aggregate comparable sessions by layout, fleet or kart when identifiable, and track conditions. A driver's observed envelope can lie below the kart's available grip.
- Flag possible washout when yaw and lateral acceleration stop building or fall relative to comparable clean passes, with a wider path where supported. Flag possible braking instability when sustained deceleration gives way to unusual yaw or braking response. Use vibration as supporting evidence and check bumps, contact and phone movement as alternatives. Steering changes and wheel lock require separate evidence to confirm.
- For validated events, record the stable lateral and longitudinal acceleration immediately before the suspected slide onset. Repeated credible points can support a separate estimated grip boundary with uncertainty. Show which lap came closer only where that reference is supported.
- Estimate kart sideslip as the difference between its heading and travel direction when both are independently constrained. Use historical data and G–G shape to help flag probable events. Down-weight speed cues that assume low slip during those events so the same assumption cannot validate itself. Defer numerical sideslip until footage validates it. Individual tire slip ratio is outside scope.
- Keep the phone in the pocket for the product. Optional reference footage can show the kart heading and steering. A venue-approved fixed chassis reference would support a controlled validation study if needed.

## Reference karting line and pace

- First offer a fast, clean recorded lap from the same layout as the reference. Overlay the driver's line and compare section time, speed and lateral separation where confidence permits.
- Once the map and kart response are validated, optimize a line for whole-lap time inside the usable track width. Model curvature, combined grip, acceleration versus speed, braking and top speed. Solve for a feasible speed profile through entry, apex, exit and the following sections. Estimate lap time from distance and speed, with a range reflecting model uncertainty.
- Label modeled pace as an estimate tied to the kart and conditions. Validate it against held-out laps and compare it with the recorded reference before presenting it as coaching.

## Approaches considered

| Decision | Alternatives | Direction |
| --- | --- | --- |
| Capture | Pocket, steering wheel, fixed chassis | Pocket for standard use. Steering wheel motion complicates the kart-motion estimate. A chassis reference could support a controlled study. |
| Track geometry | Drive-only reconstruction, preselected layout | Start with the Carlsbad layout. Geometry gives the inertial fit stronger constraints and makes a reusable start/finish line possible. |
| Estimation | Inertial filter, offline map-constrained smoothing | Build the filter baseline and adopt the smoother for reconstruction if independent validation shows a gain. |
| Coaching benchmark | Recorded fast lap, modeled optimal lap | Recorded first. Model the optimal line once physical scale, speed and grip are credible. |

The first platform is native iOS, piloted on the driver's iPhone 16 Pro. The driver has a Windows PC and prefers a free, private install. The initial deployment candidate is a hosted macOS device build signed and sideloaded from Windows. Other devices and numerical release thresholds remain open. The existing [browser mockup](../../../zerotrack-mockups.html) illustrates the comparison and G–G interaction using sample data. The [build and validation plan](../plans/2026-12-10-zerotrack.md) and [Carlsbad field sheet](../../zerotrack-carlsbad-field-sheet.md) accompany this spec.

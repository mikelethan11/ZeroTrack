# ZeroTrack Implementation Plan

**Goal** — Build and validate a pocket-phone indoor karting recorder, then add comparison and coaching as the measurements earn it.

**Architecture** — Capture locally on the phone and replay the immutable raw session through an offline analysis pipeline. Store versioned track data and derived results separately so new algorithms can reprocess old runs.

**Tech stack** — SwiftUI and Core Motion on iOS, a portable session export, and an offline analysis harness. The first test device is an iPhone 16 Pro.

**Spec** — [ZeroTrack product and telemetry spec](../specs/2026-12-10-zerotrack-design.md)

## Personal iPhone pilot from Windows

The [Windows install and test guide](../../windows-install.md) covers the current pilot. Apple signing happens on the Windows PC. The public repository contains source and test fixtures. Keep real recordings, timing sheets and credentials private.

1. Edit ZeroTrack on Windows or in the current workspace and push the source. The [iPhone workflow](../../../.github/workflows/iphone.yml) runs manually or when a maintainer pushes an `iphone-*` tag.
2. In the GitHub Actions tab, start the workflow. The hosted macOS runner uses Xcode to compile the recorder for a physical iPhone, packages the unsigned app as an IPA, and uploads it as a build artifact. Everything on the Mac runs automatically. Diagnose build failures from the Actions logs.
3. Download and extract the artifact on Windows. Connect the iPhone over USB, trust the computer and use a Windows sideloading tool such as Sideloadly to sign and install the IPA with a free Apple Account. Keep Apple Account credentials out of GitHub. Enable Developer Mode if iOS prompts for it. Confirm the app launches and exports a readable session.
4. Disconnect USB and run separate full session-length tests in foreground Pocket mode and with the phone locked. Check accelerometer and gyroscope timestamps independently for continuous coverage, achieved rates and gaps. Installation success and capture reliability are separate checks.
5. Verify signing validity before the Carlsbad trip. Free signing generally lasts seven days. Bring the Windows laptop, a USB data cable and the IPA for backup. Re-sign before the visit if needed, and verify that the app still opens before the first heat. Save session exports outside the app.

### GitHub Actions budget

The repository is currently public. Standard GitHub-hosted runners are free for public repositories. The [first tagged build](https://github.com/mikelethan11/ZeroTrack/actions/runs/49220121758) used Xcode 16.4 and took about a minute without simulator launch checks.

If the repository moves to private hosting, check the current quota in GitHub billing. For planning, use GitHub Free's published private-repository allowance of 2,000 Actions minutes per month and the 10× multiplier for standard macOS runners. That gives about 200 minutes of Mac runtime per month if no other jobs draw on the same allowance. At 5 minutes per build, budget about 40 runs. At 10 minutes per build, budget about 20. Failed runs also use runner time. These figures are estimates. Confirm the current quota and multiplier before using private runners. [GitHub Actions billing documentation](https://docs.github.com/en/billing/concepts/product-billing/github-actions)

Trigger builds manually for ordinary updates. Download and keep a copy of the IPA that passes the device test. Re-signing that IPA on Windows uses zero GitHub Actions minutes.

## Build and validation order

| Step | Build | Data needed | Check before advancing |
| --- | --- | --- | --- |
| 1. Capture and export | Record raw accel/gyro, device metadata, sensor timestamps, interruptions and rate diagnostics. Add a local export that survives an interrupted recording. | Target phone and bench recordings with standing, pocketing, sitting, stillness and screen lock. | Reopen an interrupted capture and verify the saved samples. On a normal run, confirm each stream spans the locked interval and report effective rate, largest gaps, clipping and battery use. Exercise a full session-length lock test. Unsupported background capture is a platform blocker. |
| 2. Prepare Carlsbad | Trace or rectify the layout, version it, mark pit and direction, and save the start/finish segment. Store geometry and metric scale separately. | Published image and date, direction, pit path, line position, and any reliable measured reference. | Reopen the layout and confirm the saved direction and line. Compare several landmarks across the map with the venue reference and record any geometric uncertainty. |
| 3. Fit a pilot run | Calibrate seated orientation and stops. Build the inertial baseline and offline track fit. Split complete laps and estimate crossing timestamps. | First ordinary sessions, timing sheets in lap order, and any known pit or restart events. | Match full laps one-to-one with official laps, including runs with partial first and last laps. Report count errors and median and 95th-percentile time error. Check wrong-direction crossings and nearby segments. |
| 4. Validate line and speed | Add soft pit, wall and low-slip turning constraints and output uncertainty. Run the fitter with and without each new constraint. | Held-out sessions, footage at visible landmarks where permitted, known scale, different naturally driven lines, and notes on any incidental contact. | Check lateral error at entry, apex and exit and whether the app identifies the wider line. Compare speeds with independently timed, measured sections. Confirm optional contact evidence improves held-out landmarks without pulling clean laps toward the walls. |
| 5. Build lap comparison | Select two compatible laps across sessions, draw only their traces, and open corner details from the map. Show winner, time gap and trace uncertainty. | Validated derived laps plus sample fixtures with tied times, partial laps and low-confidence position. | Verify two distinct traces, correct corner and signed time difference after swapping laps, and clear behavior when timing or line confidence is low. Ask a novice to point out where time was gained from the display. |
| 6. Add advanced telemetry | Link the corner scrubber, spatial trace and G–G samples. Build the repeated-load envelope and compare the selected laps on the same reference. | Clean aligned samples across laps and sessions, with kart and condition metadata where available. | Confirm units, signs and sample synchronization on both laps. Check that a single spike cannot define the envelope and that sparse directions stay visibly uncertain. |
| 7. Validate slide evidence | Flag likely washout and braking instability, summarize stable pre-event loads, and compare heading with path where feasible. | Annotated natural events and clean passes through the same sections, with video when available. | Report missed events and false positives on held-out sessions, including bumps, phone shifts and traffic. Compare speed error with and without the slip flag. Keep degrees and an estimated grip boundary gated on sufficient independent validation. |
| 8. Add reference pace | Overlay the fastest clean recorded lap first. Fit kart acceleration and braking, then evaluate a track-constrained line and speed optimizer. | Metric geometry, validated speed traces, credible grip envelope, clean benchmark laps and comparable kart groups. | Compare modeled speeds and time ranges with held-out runs. Check that the path stays inside barriers and the speed profile respects acceleration, braking and combined grip. Keep the recorded reference usable when the model has insufficient support. |

## How to score the pilot

- Keep whole sessions separate for tuning and validation. Where the data allows, hold out a second kart or day to check transfer.
- Set release thresholds before scoring the held-out data. Proposed starting targets for discussion are exact full-lap count, 95th-percentile lap-time error within 0.20 seconds, and correct identification of the wider line at least 90% of the time on independently verified comparisons with at least one kart width of separation. Measure lateral error and speed error even where reference equipment limits precision. Smaller line differences and mph targets need reliable reference data before setting a threshold.
- Inspect failures that can produce a convincing but wrong result. Include phone reseating, pit stops at different positions, a changed layout, a straight with ambiguous side-to-side position, traffic, and an apparent slide that is actually a bump or contact.
- Publish results by device and track layout. A failed check gates the dependent claim. For example, reliable split timing can ship before precise lateral coaching, and a G–G diagram can ship before an estimated grip limit.

The first data collection can proceed with official timing and notes. The [Carlsbad field sheet](../../zerotrack-carlsbad-field-sheet.md) shows what to collect with and without a recorder.

# ZeroTrack

A pocket recorder for indoor karting. The first native iPhone pilot saves high-rate motion streams, shows live rotation and timing diagnostics, and exports an interrupted or finished run. No GPS, network account or external hardware is required during capture.

**[Install from Windows](docs/windows-install.md)** · [Build or download the IPA](https://github.com/mikelethan11/ZeroTrack/actions/workflows/iphone.yml) · [Session worksheet](docs/drift-session-record.md)

## First run

Tap the circuit card to set the venue, kart and pocket. Start before moving, leave the app in **Pocket mode** and stop after sitting still at the end. Open the saved session to inspect both sensors and export a JSON Lines log. On a physical iPhone, test actual screen lock separately. iOS may suspend recording in the background.

The circuit drawing is illustrative. This pilot captures the data needed to validate lap detection, driving lines and speed in later versions. The [comparison mockup](zerotrack-mockups.html) uses sample data.

## Build

- The native target in `iOS/ZeroTrack.xcodeproj` uses SwiftUI and Core Motion, iOS 17+, with no third-party dependencies.
- GitHub Actions runs `bash scripts/build-iphone.sh` on a standard macOS runner only for a manual request or a pushed `iphone-*` tag. It tests the storage and diagnostics code, builds for arm64 iPhone, checks the app and packages `Payload/ZeroTrack.app` in an unsigned IPA. Apple credentials stay off CI. Tag builds also check simulator launch and capture six screenshots. For manual builds, select that check only when needed.
- On a Mac with Xcode, the same script produces `build/ZeroTrack.ipa`. The screenshots use sample sessions only when compiled for the simulator with the SCREENSHOTS flag. For ordinary development on Windows, edit source and use the GitHub workflow to compile.
- The repository is public. Never commit session logs, private keys, provisioning profiles or Apple Account credentials.

## Visual design

The app uses a neutral palette. The upright wordmark has a white stroke with a colored center following local curvature. Green marks straight segments and red marks tighter bends. The app icon uses the same Z. The rendered artwork is bundled in the asset catalog. To regenerate it manually from the repository root with Node and Inkscape installed, run `node scripts/wordmark.mjs | bash`.

## Export schema 1

Each `.jsonl` file has one JSON object per line. The first row contains `info` including a run UUID, venue, kart, pocket, model, system and build versions, start uptime and requested rate. Foundation dates (`wall` and `started`) are seconds since 2001-01-01 00:00:00 UTC. Battery is a fraction or omitted if unavailable. Keep sensor timestamps separate. The streams arrive asynchronously and may have different sample rates. `t` is sensor uptime minus the start uptime in seconds. Coordinates use the phone's axes.

| Row type | Values in order |
| --- | --- |
| accel | Raw x, y, z in g including gravity |
| gyro | x, y, z in rad/s |
| mag | Magnetometer x, y, z in µT |
| motion | User acceleration xyz and gravity xyz in g, attitude quaternion w, x, y, z in an arbitrary horizontal frame with vertical Z |
| start, stop | Session boundaries with wall time |
| active, inactive, background, shield, unshield | App state or pocket cover change |
| warning | A sensor issue in `note` |

Each sensor requests 200 Hz. The device sets the actual rate. Effective rate is count divided by total elapsed time. The largest gap includes leading and trailing gaps. Missing `stop` indicates interruption. Saved rows remain usable up to the last complete line. The app flushes approximately once per second and can rebuild a missing index. Peak absolute axes are kept in the index, but sensor clipping limits are unverified.

To check an export on Windows with Python 3, run `py scripts/check-session.py "C:\path\to\ZeroTrack-log.jsonl"`. Exit code 1 flags an interrupted or suspect required stream. This format is independent of the third-party Carlsbad ZIP. Conversion and independent validation are needed before running that research pipeline.

## Research

[Product spec](docs/superpowers/specs/2026-12-10-zerotrack-design.md) · [Build plan](docs/superpowers/plans/2026-12-10-zerotrack.md) · [Whole-session drift method](docs/whole-session-drift.md) · [Track notes](docs/zerotrack-carlsbad-field-sheet.md)

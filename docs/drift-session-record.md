# ZeroTrack session record

Duplicate for each recording. Use elapsed seconds from the start of the raw file. Leave unknown values blank and distinguish observations from estimates. This worksheet is for people and is not parsed by the replay scripts.

## Driver notes

- Session, local date, venue, layout version and direction
- Kart number, class and any speed restrictions
- Phone, OS, recorder version, pocket, screen direction and any movement
- Seated pause before launch and after parking
- Same parking direction and row at both stops? Approximate change in parking positions, ahead or behind
- Lap sheet or timing source, known start/finish location and slow return after the final timed lap
- Independent references available, such as synchronized video or a measured section

| Lap or elapsed time | Corner or location | Event or change of line | Evidence and certainty |
| --- | --- | --- | --- |
| | | | |
| | | | |
| | | | |

## Analyst setup

- Raw file ID and checksum, processing version, settings file and output folder
- Channel names, units and axis signs, time origin, actual rates, gaps and clipping
- Selected seated windows, start and stop instants, phone shifts, and excluded intervals with reasons
- Motion template, direction, expected winding, correlation peaks, rejected matches
- Timing source, clock offset and uncertainty, individual lap durations
- Pit release, circuit entry and exit, last timed crossing and parked time
- Training passes, excluded passes, held-out blocks and independent checks reserved before tuning

| Pass | Kind | Boundaries in s | Ordered turn times in s | Manual inputs and missing events |
| --- | --- | --- | --- | --- |
| | Out-lap | | | |
| | Complete | | | |
| | In-lap | | | |

## Estimates and acceptance

- Parked-heading correction and cycle-closure estimate in degrees/s, model selected and reason
- Slope test result, block stability and held-out heading error
- Forward acceleration offset in m/s², correction coefficients, anchor count and held-out speed error
- Magnetic speed scale, spectral evidence, magnetic heading agreement and rejected intervals
- Progress grid size, smoothing widths and units, blend interval, reference exclusions
- Same-frame endpoint X and Y, stationary speeds, negative or implausible velocity intervals
- Largest pairwise gap by progress, percentage within 2 m, 95th percentile, clock sensitivity and missing coverage
- Out-lap, last timed lap and in-lap median and worst landmark gaps
- Synthetic line change inserted and recovered, independent position checks, unresolved scale or timing error
- Which outputs are credible for this session? Which should be withheld? Record the reason.

| Variant | Fixed comparison clock | Within 2 m | P95 gap in m | Endpoint X and Y in m | Lost motion or concern |
| --- | --- | --- | --- | --- | --- |
| Inertial baseline | | | | | |
| Magnetic speed only added | | | | | |
| Magnetic heading also added | | | | | |
| Rolling corrections | | | | | |
| Full method with acceleration check | | | | | |

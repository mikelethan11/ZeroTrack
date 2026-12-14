# ZeroTrack whole-session drift correction

**Goal.** Reconstruct a kart’s path from a phone in a snug pocket, from the first seated stop to the last. Preserve real differences in where the driver turned, braked and accelerated. Keep one continuous estimate in metres and record which corrections were active.

**What to reuse.** Reuse the order of operations and the checks below. Estimate the phone alignment, sensor offsets, lap timing, turn sequence and magnetic model again for every recording. Carlsbad T1 is a worked example. All numerical tuning values in this guide are experimental.

### How the corrections work together

1. Find the seated stops and establish which way the phone faces relative to the kart. Use gravity to identify up and the relationship between yaw and acceleration to identify sideways.
2. Estimate one heading correction for the session. Fit speed using forward acceleration, zero speed at the stops and short, stable turns where the gyro provides a speed cue.
3. Test magnetic speed and heading separately. Keep a result without either cue so a faulty magnetic model is visible.
4. Identify the same sequence of turns on successive passes. Match progress by estimated distance between those events. This lets a slow in-lap take longer than a flying lap.
5. Remove slow changes in heading and distance per progress step. Allow an additional change only where integrated acceleration supports it. Remove persistent velocity drift and integrate once.
6. Check the result against withheld observations, pit geometry and the ability to retain a known change of line. Report the sensitivity to how laps were matched.

### Why the pit lane is different

On track, the kart revisits the same bends in order. In the pits it can stop short, queue, reverse or take a shortcut. Apply the sensor calibration continuously. Apply the repeating-circuit corrections only where the turn sequence is supported. The resulting pit displacement is a useful check precisely because the estimator leaves it free.

**Scope.** This is an offline research method. It does not use GPS, a target racing line, a map, wall contacts or a per-lap reset. Repeated motion still acts as a prior and can reduce genuine variation. Overlap alone cannot establish metre-level accuracy.

## Prepare a recording

### What the driver should capture

- Begin recording before moving. Put the phone in a snug pocket, sit down and remain still for several seconds if possible. Leave the phone alone until parked. Pause while seated again before standing.
- After the run, save the original export and timing sheet. Note kart, layout, driving direction, pocket and phone orientation. Record whether start and end faced the same way and roughly how many kart positions separated them.
- Note pit release, pit entry, slowdowns, spins, reverse, long queues, phone movement and memorable changes of line by lap or corner. Approximate notes are useful. Leave uncertain events unlabelled.
- Where permitted, retain synchronized video or an independently timed stretch of known length. Reserve some observations for checking the result. No deliberate contact or loss of control is needed.

### What the analyst should inspect first

Use monotonic elapsed seconds. Preserve raw samples, axes, units and sensor status. Inspect timestamp order, duplicate times, clipping, gaps and sample rate by channel. Put each stream on the same time axis by its timestamps. Avoid interpolating across long gaps or treating a missing sample as zero.

The study used gravity and gravity-removed acceleration in m/s², angular velocity in rad/s, attitude quaternions and three raw magnetic axes. Convert g to m/s² by multiplying by 9.80665. Check gravity sign, quaternion ordering and the direction of the attitude transform. At rest, linear acceleration should be near zero and the gravity magnitude near 9.81 m/s² if expressed in SI units.

**Carlsbad example.** The four main motion streams shared 60,079 exact timestamps at roughly 100 Hz. Magnetic samples had their own clock. The solver used 0.1 s steps. Heading integration kept the native gyro timestamps, and the magnetic spectrum used the original high-rate data. Filtering the raw recording down to 10 Hz first would lose the magnetic cue.

**If the recording is incomplete.** A quiet interval with a phone in hand is a poor substitute for a seated stop. With only one confirmed stop, use that velocity constraint alone, estimate acceleration bias from reliable corner pairs and skip the two-stop heading constraint. With a phone shift or long gap, split the calibration and flag any unresolved alignment between segments.

## Recover the kart axes and find repeated turns

### Establish the coordinate frame

Use a right-handed frame with forward X, left Y and up Z. In the final plot the first seated stop is the origin and the initial heading defines positive X. Angles increase counterclockwise. The Carlsbad laps turn clockwise overall. Use radians in calculations and degrees for display.

For the gravity convention in this export, let `u = −g / norm(g)` point up. For measured angular velocity `ω` and linear acceleration `a` calculate

`r = dot(ω, u)` and `a_horizontal = a − dot(a, u) u`.

Here `r` is the signed yaw rate. Project a fixed phone axis into the horizontal plane and normalize it to form `e1`. Set `e2 = cross(u, e1)`. Express horizontal acceleration in these two axes. Use another fixed axis if the first is nearly vertical, maintaining continuity when changing basis.

### Find a repeatable clock

Smooth yaw just enough to reveal turns. Find a distinctive sequence of several turns and locate successive occurrences by normalized cross-correlation. Subtract the mean in each window and divide the dot product by both signal norms. Look for a plausible period, clear peaks, correct turn order and stable spacing. Reject ambiguous matches before fitting drift.

At Carlsbad the search used a 20 Hz time grid, Gaussian smoothing with 0.20 s standard deviation and an eight-second template. The analyst supplied rough search centres. The program searched within 2.5 s of each and required correlation above 0.85. Thirteen matches defined twelve motion cycles. A matching turn can occur anywhere on a lap. Keep this clock separate from the official start/finish clock.

### Estimate the sideways direction

For each reliable cycle, smooth the gyro and horizontal acceleration using a Gaussian standard deviation of about 0.16 s. Where `abs(r) > 0.45 rad/s`, sum `r × a_horizontal` using scalar multiplication in the horizontal basis. Left turns and right turns both reinforce the same leftward axis because both signs reverse. Normalize the sum.

Interpolate these axis estimates between cycle midpoints and renormalize. If left has components `(l1, l2)`, forward has components `(l2, −l1)`. Project acceleration onto both. Check that launch is positive and braking negative. Weak sums or abrupt axis jumps need review. This estimates pocket alignment and does not give each lap its own gyro bias.

## Correct heading once per session

A constant yaw-rate error accumulates with elapsed time. An error of 0.1°/s becomes 3° in 30 seconds. A small heading error then sends part of the estimated forward speed sideways. Integrate the unwrapped angle with the trapezoidal rule at actual sample times.

### When both parked headings are known

If the kart faces the same direction at both stops and the phone stays aligned, the net signed angle should be an integer number of revolutions. Let `T` be elapsed time and `H` the integral of measured yaw across both stops. Check the turn count `N` against the signed turn history before accepting the nearest integer.

`N = round(H / (2π))`

`bias = (H − 2πN) / T`

`heading(t) = integral of r from start to t − bias × (t − start)`

At Carlsbad, the two selected instants were 90.0 and 552.5 s. The gyro accumulated −4,686.29°. The nearest total was −4,680° or −13 turns. A residual of −6.29° over 462.5 s gives about −0.0136°/s. Subtracting this bias adds 6.29° gradually. This was the heading used to build the final path before optional magnetic and rolling corrections.

### When the pit heading is uncertain

For each complete motion cycle calculate `error = measured turn − expected turn`. For a simple clockwise circuit the expected turn is −2π. Verify the signed winding for the actual layout. Exclude spins, shortcuts and unreliable matches. Robustly fit `error ≈ bias × duration` through zero. The study used Huber loss with an 8° transition. Compare against the stationary gyro mean and any credible parked-heading estimate.

**Test for drift over time.** Plot each cycle’s implied bias against midpoint time. A linear rate model predicts `error ≈ duration × (b0 + b1 × (midpoint − reference time))`. Keep the slope only if it persists across blocks and improves withheld heading closure. Integrate that one function over the session. Never apply the individual cycle estimates as corrections.

**Two paths in the code.** The speed solver compared heading inputs on held-out cycles and used exported attitude with cycle closure and a pit heading adjustment. The plotted trajectory used the parked-heading gyro calculation above. Their biases belong to different estimates. Adding both would double-correct the angle.

## Estimate speed without allowing reverse drift

### Start with two independent kinds of evidence

A seated stop sets speed to zero. With zero speed at both ends, a first estimate of mean forward acceleration error is `b = integral(a_forward) / T`. Subtract it throughout. The integral then returns to zero by construction. Intermediate speeds can still be wrong because tilt, cross-axis leakage and sliding change over time. At Carlsbad this simple integration reached −15.56 m/s.

When sideways speed changes slowly, lateral acceleration is approximately forward speed times yaw rate. A useful speed observation is `v_turn = a_left / r`. For example, 7.85 m/s² at 0.785 rad/s gives 10 m/s, about 22 mph. Acceleration along the kart can occur simultaneously. During a slide the neglected rate of change of sideways speed can dominate. Reject near-zero yaw, inconsistent signs, unstable ratios and suspected sliding.

The example searched for peaks in absolute yaw of at least 0.75 rad/s separated by 1.4 s. At five consecutive 0.1 s samples centred on each peak, absolute yaw had to exceed 0.6 rad/s, every ratio had to lie between 2 and 20 m/s and their range had to be under 3 m/s. The median became a soft speed observation. The run yielded 139 such observations.

### Fit one speed history

A simple forward-only solver minimizes the sum of squared residuals below. Use `Δ` for one time step and `Δ²` for a second difference. These weights are specific to the 0.1 s grid.

- `2.2 × (Δv − mean corrected forward acceleration × Δt)` keeps speed changes consistent with acceleration.
- `1.3 × Δ²v` discourages sharp changes and `0.015 × v` weakly limits unsupported speed.
- `0.80 × (v − v_turn)` ties the fit to reliable turns.

Fix confirmed stop speeds to zero and constrain forward speed to be nonnegative for forward-only travel. If reverse is confirmed, separate that interval and label it explicitly. Check how many samples sit on the lower bound. A long run at zero while the kart is moving signals a failed model.

**Sanity check.** Hide some turn observations and predict them. At Carlsbad the simple fit reduced the root mean square disagreement with withheld racing observations from 18.55 to 0.99 m/s. These observations come from the same sensors, so retain an independent speed check.

## Refine acceleration and velocity

### Learn acceleration errors from corner pairs

Compare consecutive speed observations in the same motion cycle, separated by 1.4 to 7 s in the study. Calculate how much forward acceleration overpredicts the change in speed.

`error = integral(a_forward) − (v_end − v_start)`

Fit that error against integrals of candidate error sources over the same interval. Start with a constant. Test adding lateral acceleration for axis leakage, yaw acceleration and squared yaw rate for phone offset, and finally shared sine and cosine terms at one and two cycles per lap for repeatable effects. Treat these as empirical corrections. Real, repeated driving inputs can also explain them.

Fit one coefficient vector with robust loss, coefficient bounds and a soft whole-session stop residual. Subtract the predicted error from measured forward acceleration. Choose the simplest model with repeatable improvements when withholding consecutive blocks of laps. The Carlsbad script used four blocks and selected the lowest held-out error. The periodic model scored 1.10 m/s against 1.36 m/s for a constant on 116 pairs.

### Allow small sideways motion

In the rotating kart frame let `v` be forward speed and `s` sideways speed. With yaw rate `r`, the two measured accelerations follow

`a_forward ≈ dv/dt − r × s`

`a_left ≈ ds/dt + r × v`

Solve jointly using midpoint velocities, differences in heading over each time step, the stop constraints and reliable turn observations. The replay weights forward and lateral increment residuals by 2.2 and 1.1. It penalizes sideways speed with weight 0.7, turn observations with 0.8 and adds a small diagonal regularizer of 0.0003 to the normal matrix. Sideways velocity may have either sign.

The script hid a subset of turn observations in each block and refit acceleration coefficients outside that block. The two-dimensional fit scored 0.59 m/s against 0.82 m/s for forward-only on 33 withheld observations. Some inputs, including parts of the heading calibration, still used the session as a whole.

**What feeds the final line.** Only the forward component from this fit supplies the speed prior for the extended method. The sideways estimate assists the speed solve. The path does not integrate it a second time or claim a measured sideslip angle.

## Test the magnetic cues separately

The same magnetometer can contain a fast periodic signal and a slower direction signal. One can be useful when the other fails. Test each against the inertial baseline. The physical source of the periodic signal remains unverified.

### Candidate speed cue

Use native magnetic samples. In the study, take a 64-sample Hann window around each solve time, remove its three-axis mean, compute a 512-point Fourier transform, combine magnitudes across axes and subtract a smoothed background from the log magnitude. For trial frequencies from 5 to 14 Hz in 0.025 Hz steps, add the scores at twice and three times the trial frequency. Verify that the sample rate supports both harmonics. Zero padding samples the spectrum more finely. The original window still determines frequency resolution.

For clear peaks, estimate `k = median(peak frequency / inertial speed)` in cycles per metre. The example used a score above 1.6 during 107–481 s and obtained about 1.139 cycles/m. Refit on each run. This calibration inherits the inertial scale. It cannot independently prove wheel speed or motor RPM.

Use dynamic programming to track plausible speed through time. The example considers 0 to just under 14 m/s in 0.025 m/s steps, within 0.8 m/s per step of the preceding state. Reward harmonic energy at `k × speed` and penalize disagreement with inferred speed and acceleration. The penalty scales are 1.1 m/s for speed and 0.15 m/s for its step change. Fade both observation and output influence between 3 and 4.5 m/s of prior speed. This avoids imposing a 3 m/s floor in the pits.

### Candidate heading cue

Smooth the raw field over about 0.07 s. Fit a three-axis constant offset and linear drift, a vertical component and two horizontal components rotating with estimated heading. Downweight the dominant interference direction and refit three times. Remove that direction and recover the horizontal field using gravity. Disable this branch when the projection is poorly conditioned or the horizontal field is weak.

Average the wrapped magnetic-minus-gyro angle as unit vectors with a nine-second Gaussian standard deviation. Give less weight to low speed and abnormal field strength. The length of the weighted mean ranges from zero for cancelling angles to one for consistent angles. Apply half the mean angle, fading from zero at agreement 0.75 to full weight at 0.90. This is a relative correction trained on the middle laps. A consistent local disturbance can still mislead it.

## Match progress across different speeds

**Phase** means progress through one circuit. The replay divides a lap into 1,000 intervals. Matching two samples to the same phase says they represent comparable progress. Neither sample receives an X or Y position from the other.

### Establish ordered turn landmarks

1. Use reliable complete laps to build a median signed yaw trace on a common fractional-time grid. Identify strong changes of turn direction. Interpolate each crossing between the adjacent samples of opposite sign.
2. At Carlsbad the six selected crossings were away from the start and end and changed by more than 1 rad/s across 40 grid intervals. Find the corresponding crossing on each pass. Check sequence, direction and spacing against the actual gyro trace.
3. Use a monotone interpolation through crossing times and the lap boundaries. Estimate the median progress rate from baseline speed and time per grid step. Integrate it to establish a shared reference distance and the phase of each crossing.
4. For partial passes, identify only the turns actually driven. This replay used manually selected approximate times for the out-lap, timed lap 12 and return, then located the nearest measured reversal. Estimate partial coverage before the first and after the last crossing from the distance travelled and the reference metres per step.

### Interpolate by distance inside each section

For neighbouring events A and B, integrate the estimated speed to get cumulative distance `S(t)`. The section fraction is `f = (S(t) − S(A)) / (S(B) − S(A))`. Map this fraction between the two reference phases. Invert the monotone relation to get the recording time for each progress step.

For example, if a driver covers 24 m of a 40 m section before slowing down, the sample belongs at 60% of that section even if only 40% of its time has elapsed. Keep time in seconds separately for analysis of gains and losses. If distance barely changes, flag the pause and avoid dividing by a tiny number.

**Clock dependency.** The extended replay uses official lap durations and an approximate first timestamp to define boundaries and calibrate the middle portion. Its progress clock therefore depends on timing information. Without a timing sheet, use a stable recurring turn as the provisional boundary and label cycles accordingly. Do not label them official laps until synchronized.

**When matching fails.** Missing turns, a spin or a changed layout can break the sequence. Keep the sensor solution there. Do not stretch an incomplete pit route to fill a lap.

## Remove slow drift over one circuit

A constant error in world velocity of just 0.1 m/s accumulates 3.1 m over a 31 s lap. The following operations estimate which part of the motion persists over approximately one circuit. They work in progress order so a slow section cannot dominate simply because the kart spent more time there.

### Define the moving window

Let `j` index equally spaced progress steps, `P = 1000`, `t[j]` be the matched time, `w[j] = dt/dj` in seconds per step, `v[j]` speed and `h[j]` continuous unwrapped heading. Use a centred finite difference for `w` and require positive steps. Denote a centred moving mean by `M`. The replay uses 1,001 samples, with the nearest complete window held constant at each end. If there is no full window, skip this stage.

### Remove a slowly changing heading offset

Let `W` be the expected signed turn in radians per complete lap, −2π at Carlsbad. Compute

`offset[j] = M(h[j] − W × j / P)`

`h_clean[j] = h[j] − offset[j] + median_reference(offset)`

Subtracting the expected winding before averaging prevents the actual turn through 360° from looking like drift. Restoring the reference median retains the common orientation. This changes estimated course through time even with a single gyro bias. It can absorb persistent true changes in alignment.

### Remove a slowly changing distance offset

`d[j] = v[j] × w[j]` gives metres per progress step.

`d_clean[j] = d[j] − M(d)[j] + median_reference(M(d))`

A driver can cover the same distance in twice the time. Using metres per step keeps the slower clock separate from distance drift. A sustained real change in line length can also be attenuated. Inspect any zero or negative corrected increment and compare against the sensor estimate before accepting a result.

### Form a displacement vector

`z[j] = d_clean[j] × (cos(h_clean[j]), sin(h_clean[j]))`

The reference medians come from the selected complete laps. Keep both uncorrected and corrected increments. The next stage tests whether the acceleration data justify removing any more of the difference between passes. Position has not yet been integrated.

## Require acceleration support before correcting

A driver can legitimately turn earlier on one lap. Replacing the resulting velocity with a typical velocity would erase the very difference ZeroTrack needs to show. Limit the correction to the component that agrees in both direction and size with a second calculation using measured acceleration.

### Define a reference difference

Let `R(y)` subtract the mean of other reliable passes at the same phase from the vector `y`. In the replay, laps 2–11 were grouped in adjacent pairs. Each member was compared with the other eight laps, excluding both members of its pair. The out-lap, timed lap 12 and in-lap used all ten reference laps. For new recordings choose reference passes by signal quality and completeness. With too little repeated data, skip this correction.

### Calculate two residuals

**Proposed change.** Smooth `R(z)` along progress to get `p`, the part of the displacement that looks unusual. The example uses a Gaussian standard deviation of about 32 progress steps, roughly one second on a 31 s lap. The width is constant in progress, so the duration varies.

**Supporting evidence.** On the time grid, construct `V` from estimated speed and heading before the moving corrections. Rotate the forward and lateral accelerations into the same world frame with that heading. The replay uses forward acceleration minus the simple stop bias here. Calculate `D = V − integral(a_world)`. Subtract an eight-second Gaussian smoothing of D from a one-second smoothing of D. This suppresses high-frequency noise and slow integration drift. Both widths are standard deviations.

Interpolate that filtered discrepancy to progress, multiply by `w` to convert m/s into metres per step, and apply `R` to get `q`. This multiplication matters. Comparing velocities directly to displacements would give longer sections disproportionate influence.

### Limit the subtraction

For nonzero `p` let `n = p / norm(p)`. Apply

`amount = clip(dot(q, n), 0, norm(p))`

`z_guarded = z − amount × n`

When `p` is effectively zero, leave `z` alone. If the proposed correction is 0.06 m per step and acceleration supports only 0.02 m in that direction, subtract 0.02 m. Opposite or perpendicular evidence permits no subtraction. Even very large support cannot reverse the original difference.

Both residuals use the same phone. Agreement reduces the risk of erasing real motion, but correlated errors can fool both. The earlier rolling adjustments and the following mean subtraction still operate even when this check permits zero.

## Integrate through the pits and verify the result

### Remove persistent world velocity

A complete circuit tends to have small net displacement. Subtract the centred one-circuit mean of the guarded displacement vector before converting back to velocity.

`V_track[j] = (z_guarded[j] − M(z_guarded)[j]) / w[j]`

This is a strong loop assumption. It reduces accumulated drift and can suppress a real sustained deviation. It does not set each lap endpoint to a chosen position. Do not apply it to the unique pit route.

Interpolate `V_track` to the time grid. Blend with baseline world velocity `V` using `V_final = V + g × (V_track − V)`. The example uses a 1.5 s transition inside each end of the matched interval. For elapsed seconds `x` from the nearer boundary, `g = sin²((π/2) × clip(x / 1.5, 0, 1))`. Outside, use zero weight. Integrate the two components once with the trapezoidal rule from the first seated stop. Do not shift or rotate individual laps.

### Checks before accepting a recording

- **Physical consistency.** Check zero speed at confirmed stops, nonnegative forward projection during forward travel, speed discontinuities at pit transitions and signed final displacement along and across the starting direction. Confirm the expected parking geometry independently.
- **Repeatability.** At 1,001 equally spaced reference progress points compute every pairwise Euclidean distance among laps 2–11. Use the largest of the 45 values at each point. At least 951 points must be within 2 m to exceed 95%. Include missing coverage in the report. Never drop a difficult lap silently.
- **Clock sensitivity.** Freeze the comparison timestamps across variants. Report results using yaw peaks, turn changes and estimated distance between turn changes. At 10 m/s a timing error of 0.2 s alone makes a 2 m along-track difference.
- **Line preservation.** Inject a known smooth sideways excursion into a baseline with consistent velocity and acceleration changes. Rerun the estimator and measure recovery at the same times. Also compare against independent footage or landmarks. A synthetic test measures attenuation under its assumptions.
- **Generalization.** Hold out consecutive blocks when tuning. Test the frozen procedure on another session. A visually tight overlay can still have the wrong shape or scale.

## Carlsbad replay and transfer checklist

### Reference values for checking a replay

The Carlsbad T1 example starts at recording second 90.0 and ends at 552.5. Pit release and entry were labelled near 104.4 and 526.9 s. The matched progress grid actually spans about 104.92–526.85 s. The official clock starts provisionally at 99.446 s. Lap 1 ends at 138.284 s, lap 11 at 448.542 s and lap 12 at 479.446 s. The slower return after lap 12 is a separate in-lap.

| Check | Expected extended result |
| --- | --- |
| Median gap at six reversals, out-lap | 1.62 m, worst 2.65 m |
| Median gap at six reversals, lap 12 | 0.42 m, worst 0.65 m |
| Median gap at six reversals, in-lap | 0.89 m, worst 0.97 m |
| Parked endpoint in the starting frame | X −21.09 m, Y −0.80 m |
| Coverage at 2 m using five yaw peaks | 20.7% |
| Coverage using the earlier turn clock | 48.3% |
| Coverage using distance between turns | 64.1%, 95th percentile 3.25 m |

The six-event gaps use distance from the component-wise median of laps 2–11 at the same reversal. They are a different test from the full-lap maximum across pairs. The parked offset along the straight still looks too large for a couple of positions. The strict requirement remains unmet.

### What to change for a new file

The Carlsbad Python files replay one recording. Passing a different ZIP without changing the configuration can give incorrect results. Replace the input schema, time ranges, template and search centres, stop windows, direction, lap count, timing offset, durations, reference groups, turn seeds, pit boundaries and plot labels. Recalculate filter widths for the actual rates and retest speed limits and magnetic frequency ranges.

Save a session record with the original file identifier, method version, manually supplied events, accepted and rejected cues, fitted coefficients, timing source and diagnostics. Export positions in one frame, per-sample correction weights, a labelled full-session plot and results with each optional method disabled. The replay currently exports positions, event times, plots and summary checks. Retaining per-sample weights is a recommendation for future implementations.

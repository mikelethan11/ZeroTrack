# Install ZeroTrack on an iPhone from Windows

ZeroTrack 0.1 is a personal test build for iPhone with iOS 17 or later. GitHub's macOS runner compiles the app. The IPA is unsigned and needs local signing. No Mac or App Store upload is needed.

## Get the build

1. Open [Build iPhone IPA](https://github.com/mikelethan11/ZeroTrack/actions/workflows/iphone.yml) while signed in to GitHub. Choose the latest successful run for the version you want. To request a fresh build choose **Run workflow**, select **main** and run it once. Normal pushes do not build. The optional simulator launch check creates a separate screenshot artifact. Download **ZeroTrack-iPhone** for the app itself. A maintainer can also push a tag starting with `iphone-`.
2. In the run summary under **Artifacts**, download **ZeroTrack-iPhone**. Extract the outer ZIP on Windows. Keep `ZeroTrack.ipa` intact. Artifacts expire after 14 days, so keep a local copy.
3. In PowerShell inside the folder containing the IPA, run `Get-FileHash .\ZeroTrack.ipa -Algorithm SHA256`. Compare with `SHA256.txt` and the checksum printed in the job log. Only install a build from a revision you trust.

## Sign and install

1. Use the [official Sideloadly site](https://sideloadly.io/) on Windows and follow its current Windows prerequisites for Apple USB drivers, iTunes and iCloud. Sideloadly is a third-party signer. Review its authentication choices before using it. Prefer local authentication and a dedicated free Apple Account. Keep credentials and verification codes out of GitHub, the app and chat.
2. Connect the unlocked iPhone by a USB data cable. Tap **Trust** and confirm your phone appears in Sideloadly. Drag in the extracted `ZeroTrack.ipa`, select the iPhone, enter the Apple Account and start signing. Complete any authentication locally. Use the same Apple Account and effective bundle ID for updates.
3. If prompted, trust the developer under **Settings → General → VPN & Device Management**. Under **Settings → Privacy & Security → Developer Mode**, enable it if required, restart and confirm. This setting can appear only after an install attempt. See [Apple's Developer Mode instructions](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device).
4. Launch ZeroTrack. Allow motion access if requested. Free personal provisioning typically lasts seven days. Check the actual expiry in the signer, renew before track day and back up sessions first. Re-signing the same IPA needs no new CI build. Deleting the app can erase its data.

## Test before driving

- Tap the track card to set a test label, kart and pocket. Start a short test before moving. Confirm the **Accel** and **Gyro** counts increase. Let the phone rest for several seconds, move it gently, rest it again, stop and choose **Finish and save**.
- Open the latest session, check samples, rates and gaps, then use **Export recording → Save to Files**. Copy the JSONL file outside the app. **Files → On My iPhone → ZeroTrack → Sessions** also holds the logs. Files ending in `.index` are caches. Share the `.jsonl` file.
- Unplug USB. Run one full heat-length test in **Pocket mode**. The screen stays on with a black cover. Hold the exit control for 1.4 seconds to return. This reduces accidental input but does not lock the phone or block system gestures. Keep the app in front.
- Separately test a real lock. Start recording, wait ten seconds, press the side button and leave it locked for a heat. Unlock, resume the app, wait ten seconds, stop and export. Compare both sensors against elapsed time. iOS can suspend the app. A gap, missing tail or interrupted status means you should use foreground Pocket mode for the pilot and retain the test file. No background audio or location service runs.
- A gap over 250 ms is a diagnostic warning. Review actual sample timing even on a green result. Do a separate recovery test by closing the app after ten seconds of recording, then reopening it. An interrupted entry should retain flushed samples. A force-close can lose the last buffer.

Keep the phone secured and do not interact with it while driving. Bring the laptop, USB cable, IPA and internet access to the track in case signing expires. Save each export, official lap sheet and rough pit notes after parking.

## Downloading on iPhone and refreshing over Wi-Fi

You can open the Actions link in Safari while signed in to GitHub and download the ZIP to Files. The GitHub app may send you to the browser. The unsigned IPA cannot launch directly from Files. For this route, do the initial signing and installation on Windows. There is no need to carry the computer while recording.

For subsequent refreshes, enable Wi-Fi sync for the paired iPhone in iTunes on Windows, apply the setting while connected by USB, then enable Sideloadly's automatic refresh option for the app. Keep the Sideloadly daemon running on an awake PC on the same network as the iPhone and confirm that it can see the phone over Wi-Fi. Refresh while the signing is still valid. If discovery or signing fails, reconnect by USB and re-sign manually. Downloading the same IPA again does not renew a signature.

A future TestFlight build would let testers install directly on the phone. It requires Apple Developer Program access, a signed distribution build and App Store Connect setup. The current workflow does not use those services.

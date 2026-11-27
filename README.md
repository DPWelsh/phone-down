# Phone Down

Your Mac's camera catches you scrolling your phone and tells you to put it down.

<img src="docs/watching.png" width="400" alt="Phone Down watching: EYES ON THE WORK., three pickups today"> <img src="docs/on-phone.png" width="400" alt="Phone Down on your phone: PHONE DOWN. with a running clock in red brackets">

<img src="docs/banner.png" width="250" alt="The banner at the top of the screen: PHONE DOWN. On your phone for 42s">

Made in the [Scandalous AI](https://scandalousai.com) look: a light scan room, pixel type, and red brackets
only on the find. Here the find is your phone. (Pictures drawn with sample pickups by `tools/render-screens.sh`.)

You sit down to work, pick up your phone for a second, and twenty minutes are gone. Screen Time lives on the
phone, which is the thing you've stopped paying attention to. Phone Down watches from the other side: the Mac
you were meant to be working on.

## How it knows

Twice a second it reads one camera frame with Apple's Vision framework, on your Mac, and drops the frame
straight after. It checks:

- **Has the computer gone untouched?** No key press, click or mouse move for 3+ seconds. Touch anything and it
  clears at once, so a phone in one hand and the trackpad in the other doesn't count.
- **Where is your head pointing?** While you type, it learns what "looking at the screen" looks like for you.
  Head tipped more than ~6° below that for 8+ seconds reads as phone. On a laptop this is the signal that does
  the work, because the phone and your hands are usually below the camera. In the first test, reading the screen
  sat within ±3° and scrolling a phone sat at +8° to +29°.
- **Is a phone in view?** Vision's built-in "phone" label, for when you hold it up.
- Head turned away with hands up in view, or your face tipped out of view with your body still there, also count.

It can't see which app is on the phone (the screen faces away from the camera). Any long pickup counts.

## What happens

| On the phone for | You get |
|---|---|
| under 12 s | Nothing. Checking a code or a text is fine. |
| 12 s | A chime, and a "Phone down." banner at the top of the screen with a running clock |
| 30 s | It says "Phone down" out loud |
| every 45 s after | "Phone down. That's 2 minutes." |
| when you're back | "Back. 1m 12s on the phone." and the day's count |

Your eyes are on the phone, so a banner alone would never be seen. The sound does the work.

The window shows the live status, today's pickups and how long each one was, and (folded away) exactly what the
camera sees with every signal. The menu bar icon shows the day's count. Closing the window keeps it watching;
click the Dock icon to bring it back.

## Privacy

- Everything runs on your Mac. The app has no network code.
- Frames are read in memory and dropped. Nothing is recorded.
- `~/Library/Logs/PhoneDown/` gets numbers only (head angle, idle seconds, label scores) so you can tune it.
- The camera light is on while it watches. Pause (30 min, 1 hour, until tomorrow) turns the camera off, and so
  does the screen going to sleep.

## Build and run

Needs macOS 14 or later on Apple Silicon, the Xcode command line tools (`xcode-select --install`), and a built-in
or USB camera. It skips an iPhone used as a Continuity Camera on purpose.

```bash
git clone https://github.com/DPWelsh/phone-down.git
cd phone-down
./build-app.sh
```

That builds `Phone Down.app`, installs it to `~/Applications` and opens it. Allow the camera when macOS asks.

The build signs with an "Apple Development" certificate if your keychain has one, so the camera permission
survives rebuilds. Without one it signs ad hoc, and macOS may ask for the camera again after each build.

### Fonts (optional)

Put font files in `fonts/` before building and they're bundled into the app. It looks for Scanline Black and
Medium (Scandalous AI's own pixel face, not included here) and Rajdhani Medium, SemiBold and Bold (free on
Google Fonts), and uses the system fonts for any that are missing. `fonts/` is git-ignored.

## Tune it

Every threshold lives in `Sources/Detector.swift` (`Tuning`) and can be changed without rebuilding:

```bash
defaults write design.danielwelsh.phonedown chimeAfter 20   # chime after 20 s instead of 12
defaults write design.danielwelsh.phonedown pitchDown 0.15  # head must tip further (radians) to count
```

Quit and reopen the app after a change. Open "What the camera sees" in the window to watch the numbers live.

## Limits

- Head down with the Mac untouched counts, so reading a book or writing on paper will set it off after 12
  seconds. Pause it for that.
- It learns your "looking at the screen" angle while you type, so give it a minute of typing after the first run.
- It uses about 12% of one CPU core while watching (measured on a MacBook Air).

## Layout

```
Sources/
  App.swift        app, window, menu bar, pause
  Watcher.swift    camera + Vision, one reading per half second
  Detector.swift   readings → "on the phone or not", every threshold
  Nudge.swift      chime, banner, voice, today's pickups, logs
  MainView.swift   the window
  LiveView.swift   the camera view and signal readout
  Style.swift      colours, fonts, buttons
assets/            the Scandalous AI wordmark
build-app.sh       build, sign, install
make-icon.swift    draws AppIcon.icns
tools/             render-screens.sh draws the README pictures without a camera
```

## Licence

MIT for the code. The Scandalous AI name, wordmark and look belong to Scandalous AI and aren't covered by it.

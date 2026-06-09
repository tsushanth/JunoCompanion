# Juno Companion

<p align="center">
  <img src="docs/demo.gif" alt="Juno Companion demo" width="280" />
</p>

A SwiftUI demo of the **low-energy logging surface** for
[Juno (YC F25)](https://apps.apple.com/us/app/juno-chronic-illness-support/id6749455368) —
the chronic-illness AI companion with 90K users and a 4.8 star rating.

The thesis is short: **patients in flare have low energy. Tapping into the
app is hard.** Voice + ambient widgets + Live Activity is the right surface
for low-energy days. The current app does symptom logging beautifully when
the user is well enough to open it. This repo is the layer that fires when
they aren't.

## What's wired

### Voice-first symptom logging — [`JunoCompanion/Audio/VoiceLogRecognizer.swift`](JunoCompanion/Audio/VoiceLogRecognizer.swift)
On-device `SFSpeechRecognizer` with `requiresOnDeviceRecognition` opt-in. The
parser extracts `SymptomKind` + severity (0-10) from utterances like
*"pain is a seven"* or *"feeling really foggy"*. Production swap is one
file: route the transcript through Juno's existing Claude pipeline for
multi-symptom + negation + emotional valence handling. The on-device parser
here is the **offline fast-path** — important during a flare when network
is the last thing the user wants to think about.

### Flare Live Activity — [`JunoCompanionLiveActivity/JunoWidgetBundle.swift`](JunoCompanionLiveActivity/JunoWidgetBundle.swift)
ActivityKit activity that fires automatically when severity ≥ 6 OR when 2+
severe entries land in a 12-hour window. Lock Screen shows dominant symptom
+ peak severity (color-coded) + hours since onset + last entry note. Dynamic
Island compact shows just the severity number; expanded shows the full
flare context plus the next medication due.

The "next med due in N minutes" pill is the most important detail — flare
days are when medication adherence drops, and surfacing the next dose
inline (without the user opening the app) is a measurable retention lift.

### Today widget — [`JunoCompanionLiveActivity/JunoWidgetBundle.swift`](JunoCompanionLiveActivity/JunoWidgetBundle.swift)
Three sizes (`systemSmall`, `systemMedium`, `accessoryRectangular`). Shows
highest symptom + severity prominently, next medication + minutes-until-due.
Background tint shifts indigo → purple based on severity. The user's
first glance of the day, every day.

### Symptom engine — [`JunoCompanion/SymptomEngine.swift`](JunoCompanion/SymptomEngine.swift)
State machine that:
- Persists entries (in-memory in demo, swap to SwiftData/Core Data prod)
- Decides when a flare opens or closes
- Manages the Live Activity lifecycle
- Computes "next medication due" pill for the activity content state

### Share to care team — [`JunoCompanion/Views/RootView.swift`](JunoCompanion/Views/RootView.swift)
One-tap `UIActivityViewController` exporting recent entries + medication
log as plain text. Direct map to the App Store description's *"share
insights with care teams"* — but as a native iOS sheet instead of an
in-app email composer.

## Map to user-evidenced opportunities

| App Store evidence | This demo |
|---|---|
| App already does voice logging | Demonstrates on-device SFSpeechRecognizer + structured-output parser, with explicit Claude swap target |
| "Saves so much time" review | Live Activity + Widget kill the "open app to log" friction entirely |
| Already integrates Oura + Apple Health | NSHealthShareUsageDescription wired; HealthKit vital trends would slot into the same Live Activity in v2 |
| Reviewers asking for medication tracking integration | Native medication scheduling + "next due" surfaced in Live Activity |
| Reviewers asking for condition-specific community | Out of scope here — this is the iOS-depth wedge, not the social layer |

## How to plug in real Juno data

The `SymptomEngine` is the swap point. Replace the in-memory `entries` /
`medications` arrays with calls to your existing backend, and route the
voice transcript through your Claude pipeline. The widget extension + Live
Activity surfaces survive any backend shape change.

## Run locally

```sh
xcodegen generate
open JunoCompanion.xcodeproj
# Cmd+R on iPhone simulator
# Long-press home screen → + → Juno to drop in the widget
```

Tap the big mic and say *"pain is an eight"* — speech recognizer parses it,
engine logs an entry, severity ≥ 6 triggers a flare Live Activity. Lock the
phone to see it. Or use the manual logger below if mic permission isn't
ready.

## Stack

iOS 17 · Swift 5.9 · SwiftUI · ActivityKit · WidgetKit · Speech ·
AVFoundation · HealthKit (wired, ready for read) · no third-party deps

## Who built this

Sushanth Tiruvaipati. Solo iOS dev with 15+ App Store apps shipped, including
multiple with shipped widget + Live Activity + on-device speech recognition
surfaces (Audexa, ScribeAI, MeetingMind, Lullaby Haven). Comfortable with
both the iOS-depth stack Juno's app needs and the empathy-first design
posture chronic illness products require.

If the "low-energy logging" surface is real and worth shipping on top of
Juno's existing app, this is the layer I'd build for real.

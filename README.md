<p align="center">
  <img src="docs/icon.png" width="128" alt="Readback icon">
</p>

<h1 align="center">Readback</h1>

<p align="center">
  Hear your own writing read aloud on a Mac: select a paragraph anywhere, press <kbd>⌥</kbd><kbd>⇧</kbd><kbd>R</kbd>, and listen.
</p>

Readback is a small menu-bar app for proofreading by ear. It is built for academic drafts: it can skip citations, footnotes, parenthetical asides and equations before the text is spoken, so you hear the argument rather than `\citep{...}` or a flattened regression equation copied out of a PDF.

It uses two services you sign up for yourself. [Google Gemini](https://ai.google.dev/) cleans up the text and [Kenpath Svara](https://platform.kenpathlabs.com/) speaks it. Your keys stay in your Mac's Keychain. The app has no server, account or analytics of its own.

**Current version:** 0.4 · Apple silicon · macOS 13 Ventura or later

---

## Features

- **Read from any app.** Select text in Word, Overleaf, a PDF viewer, Mail or a browser and press <kbd>⌥</kbd><kbd>⇧</kbd><kbd>R</kbd>. Press it again to stop. You can also use **Services → Read with Readback**, or paste text into the Readback window.
- **Cleanup presets for academic writing.**
  - **Academic prose** keeps your wording but leaves out citations, equations, footnotes and parenthetical asides.
  - **Read the math** speaks equations in words.
  - **Email thread** reads only the newest message and skips quoted replies and signatures.
  - **As written**, **Plain Markdown** and **Skip LaTeX extras** run entirely on your Mac with no AI call.
- **PDF equation filter.** Text copied from a typeset PDF often breaks equations into stray symbols and lines. Readback recognizes and removes these while keeping prose that reports numbers, such as percentages, sample sizes and p-values.
- **A check on AI cleanup.** With **Academic prose** and the PDF filter on, Gemini may only return ordered excerpts of your source. If it adds or rewrites words, Readback stops that batch and tells you.
- **Preview before you listen.** **Preview** shows the *Spoken text* tab with exactly what will be read. It uses no speech credits.
- **Streaming playback.** Audio starts as soon as the first samples arrive. The next paragraph is prepared while the current one plays. Pause, resume, replay the current passage or stop at any time.
- **Voice library.** Search Kenpath voices by name, language or accent, play a free sample, and add voices to your picker. Save named voice presets with your own speed.
- **Custom presets.** Write your own reading instruction, for example "Skip table notes", and save it as a preset.
- **Spending limits.** Daily limits for Gemini (default US$0.05) and Kenpath (default 20,000 characters), with today's usage shown in **Presets → Usage**.
- **Small and native.** A single Swift/SwiftUI binary of about 1 MB. No Python, Node or Electron.

## Install

1. Download `Readback-Mac.zip` from the [latest release](../../releases/latest).
2. Double-click the ZIP and drag **Readback.app** into **Applications**.
3. Open it from Applications. A waveform icon appears in the menu bar and the Readback window opens.

> **"Apple could not verify Readback…"** Readback is ad-hoc signed, not notarized by Apple. Try to open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**. See [Apple's instructions](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac). You can also [build it yourself](#build-from-source).

To check your Mac, choose **Apple menu → About This Mac**. The chip should be Apple M1 or later.

## Set up your keys (about five minutes)

Click **API Keys** in the Readback window. Each row has a **Get key ↗** link.

| Service | What it does | Where to get a key |
|---|---|---|
| **Kenpath** | Generates the voice | [platform.kenpathlabs.com → API keys](https://platform.kenpathlabs.com/dashboard/keys). Keys begin with `sk_live_`. |
| **Google Gemini** | Cleans up the text before it is read | [Google AI Studio → API keys](https://aistudio.google.com/api-keys). Use the default project or create one called *Readback*. |

Paste each key into its box and click **Save**. You should see *Saved to Keychain*. Both services have free allowances, so start there.

You only need the Gemini key for the AI presets. The local presets (**As written**, **Plain Markdown**, **Skip LaTeX extras**) need only Kenpath.

A step-by-step walkthrough for each provider is in [docs/SETUP.md](docs/SETUP.md).

## Using Readback

### Your first paragraph

Paste this into the window:

> The seminar starts at noon (bring your notes). Lunch follows.

Choose **Academic prose**, pick a voice and click **Read aloud**. You should hear both sentences without the aside in parentheses.

### Reading from another app

1. Select a paragraph anywhere.
2. Press <kbd>⌥</kbd><kbd>⇧</kbd><kbd>R</kbd>. The first time, macOS asks you to allow Readback under **System Settings → Privacy & Security → Accessibility**. This lets Readback read the selection.
3. Press <kbd>⌥</kbd><kbd>⇧</kbd><kbd>R</kbd> again to stop. After you edit, select the revised text and press it again.

If an app doesn't expose its selection, try **Services → Read with Readback** in that app's menu, or paste the text into Readback.

### Controls

| Where | What |
|---|---|
| Main window | Cleanup preset, voice, *Filter PDF equations*, **Preview**, **Read aloud**, Pause/Resume, Replay, Stop (<kbd>Esc</kbd>) |
| Menu-bar icon | Status, Open Readback, Pause/Resume, Replay passage, Stop reading, Quit |
| **Presets → Cleanup** | Edit a reading instruction, **Save changes** or **Save as new preset** |
| **Presets → Voice** | Choose a voice, set speed (0.7×–1.5×), save a named variation |
| **Presets → Usage** | Gemini model (3.1 Flash-Lite recommended, 2.5 Flash-Lite for legacy projects), daily limits, today's usage |
| **Browse voices…** | Search the Kenpath catalog, play samples, **Use voice** |

### Tips

- Readback works best on whole paragraphs. The AI works one batch at a time, so instructions that compare distant sections may need a shorter selection.
- PDFs sometimes copy symbols as ordinary letters. When exact numbers matter, check the **Spoken text** tab in Preview.
- Unchanged paragraphs reuse their cleaned text and audio until you quit, so replaying after a small edit is quick and cheap.

## Privacy and cost

- **Keys** are stored in your login Keychain. Each key is sent only to its own provider over HTTPS. The app does not follow redirects.
- **AI presets** send the selected passage and your reading instruction to Google's Gemini API. **Read aloud** sends the prepared text to Kenpath. Local presets send nothing to Google.
- **Nothing else leaves your Mac.** Cleaned text and audio are cached in memory only for the current session. Presets, chosen voices and usage counters are saved in macOS preferences. Readback has no telemetry.
- **Limits are estimates.** Readback reserves an estimated cost before each Gemini request and reconciles it when token counts come back. Your provider dashboards are authoritative for billing.

## Build from source

You need Xcode or the Xcode Command Line Tools (`xcode-select --install`), with Swift 5.9 or later.

```bash
git clone https://github.com/econabhishek/readback.git
cd readback/Source
./build.sh                 # builds and ad-hoc signs Source/Readback.app
open Readback.app
```

`./build.sh /Applications/Readback.app` builds straight into Applications.

Run the PDF-equation tests:

```bash
cd Source
swiftc -parse-as-library Keys.swift PDFMath.swift Engine.swift Stream.swift Tests/PDFMathTests.swift -o /tmp/readback-tests && /tmp/readback-tests
```

To make a release ZIP, run `scripts/package.sh`. It writes `dist/Readback-Mac.zip`.

### Code layout

| File | Role |
|---|---|
| `Source/Main.swift` | App delegate, menu-bar item, hotkey and Services entry points |
| `Source/UI.swift` | Main window, Presets sheet and voice library (SwiftUI) |
| `Source/Reader.swift` | Reading pipeline: paragraphs, cleanup, prefetch, playback state |
| `Source/Engine.swift` | Presets, local cleanup, Gemini and Kenpath requests, caching, usage limits |
| `Source/PDFMath.swift` | Detects and removes equations from PDF-copied text |
| `Source/Stream.swift` | Streams 24 kHz PCM audio from Kenpath into playback |
| `Source/Shortcut.swift` | Global ⌥⇧R hotkey and selection capture through Accessibility |
| `Source/Keys.swift`, `KeySetup.swift` | Keychain storage and the API Keys sheet |

## Troubleshooting

| Problem | Fix |
|---|---|
| "⌥⇧R is in use" | Another app has the shortcut. Use **Services → Read with Readback** or paste the text. |
| Shortcut does nothing | Allow Readback in **System Settings → Privacy & Security → Accessibility**. If it is already on, toggle it off and on again after an update. |
| "declined the key" (401/403) | Re-copy the key from the provider and save it again in **API Keys**. |
| "could not find the selected model" (404) | Switch the Gemini model in **Presets → Usage**. |
| "quota or rate limit reached" (429) | Check your provider dashboard, or raise the daily limit in **Presets → Usage**. |
| Gemini cleanup "mismatch" | The AI changed your wording. Try a shorter selection, or use **Skip LaTeX extras**. |

## Requirements and limits

- Apple silicon only (arm64). An Intel or universal build is not provided yet.
- macOS 13 Ventura or later.
- You need your own Kenpath account, plus a Google Gemini account for the AI presets.
- The app is ad-hoc signed and not notarized.

## License

[MIT](LICENSE) © Abhishek Arora

Readback is an independent project. It is not affiliated with Google or Kenpath Labs.

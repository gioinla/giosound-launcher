# 🎛️ Giosound Launcher

**A Mac app launcher made for musicians — and for people who hate hunting for apps.**

Pinch your trackpad with 4 or 5 fingers and every app you own pops up, sorted into big
color-coded groups: 🧠 LLMs, 🤖 AI tools, 🎚️ DAWs, 🎹 synths, 🥁 drums, 🎧 effects,
🎬 video, ✍️ writing and more. Type a name — **spelling doesn't matter**.

Big text, colors, emoji, few words — easy on the eyes and easy to read.

## What it does

- **🧭 Launcher** — opens over everything with a 4/5-finger pinch (or `Control + Option + L`).
  Fuzzy search finds "serum" when you type "seerum" or "syrum".
  Right-click any app to move it to another group or hide it.
- **🎛️ Synth Player** — play *every* instrument plugin (AU) you own without opening a DAW.
  Click through synths, flip patches with the arrow keys, tweak the synth's real screen,
  save your sounds. Works with your laptop keys or any MIDI keyboard — no setup, no routing.
  (`Control + Option + P`)
- **🎹 Play Keys** — turns your laptop keyboard into a MIDI keyboard for *any* app,
  and it keeps working when you click into a synth window. (`Control + Option + K`, Esc to stop)
  Shows up as a MIDI input called **Gio Keys**.
- **🎨 Icon art** — apps with Apple's blank white icon get a colorful icon instead.
- **💬 Chat apps** (optional) — DeepSeek, Kimi and Qwen as real Mac apps.

### Laptop keys

```
 W E   T Y U   O P        ← black keys
A S D F G H J K L ; '     ← white keys (A = C)
Z / X  octave down / up      C / V  softer / harder      Space  sustain
```

## Install (Apple Silicon Mac, macOS 14 or newer)

1. Download this project: green **Code** button → **Download ZIP**, then unzip it.
2. Open **Terminal**, type `cd ` (with a space), drag the unzipped folder into the window, press Return.
3. Run:
   ```
   ./install.sh
   ```
   If it asks to install Apple's developer tools, click **Install**, wait, then run it again.

That's it — it starts now and every time you log in.

- **Play Keys** needs one permission: macOS will ask for **Accessibility** the first time — click
  Open System Settings and switch on *Giosound Launcher*.
- To remove it: `./uninstall.sh`

## Good to know

- Building from source (instead of downloading an app) means macOS won't block it.
- Your groups and settings live in `~/Library/Application Support/GioLauncher/settings.json`.
- Groups are defined in `Sources/Groups.swift` — add your own apps' names there.
- The trackpad pinch uses a private macOS framework. Apple's own Apps grid is closed
  automatically when you pinch, so you keep all your normal gestures.

## License

MIT — free to use, change and share.

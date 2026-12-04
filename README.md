<p align="center"><img src="Resources/icon.png" width="160" alt="Giosound Launcher icon"></p>

# 🎛️ Giosound Launcher

> 🧪 **Free test version (beta).** This is a hobby project shared for testing. It may have bugs,
> and some plugins or apps may not open or may crash. **Use at your own risk** — see the
> [disclaimer](#%EF%B8%8F-disclaimer) below.

## ⬇️ [**Download Giosound Launcher**](https://github.com/gioinla/giosound-launcher/releases/latest/download/Giosound-Launcher.zip)

*For Macs with Apple chips (M1, M2, M3, M4…) running macOS 14 or newer.*

### How to install (2 minutes)

1. Click **Download** above. Open the file you downloaded — you get **Giosound Launcher**.
2. Drag **Giosound Launcher** into your **Applications** folder.
3. Double-click it. The Mac will say it can't check the app (it's free and not from the App Store) — click **Done**.
4. Open  → **System Settings** → **Privacy & Security**, scroll down, click **Open Anyway** next to *Giosound Launcher*, and confirm.
5. 🎉 The launcher pops up. From now on: **pinch with 4 or 5 fingers** on the trackpad, or press **Control + Option + L**. It starts by itself when you log in.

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

### Why it's easy to use (the research behind it)

- **Small labeled clusters** — look-alikes sit together under one label (all the 303s, all the
  808s, all the Junos, every "Augmented …"). People find things faster in small named chunks
  than in one long list.
- **Color + emoji + icon, not just words** — you *recognize* instead of having to *read and remember*.
  Apps with no icon get a colored tile with their first letters, in their group's color.
- **Same place every time** — A–Z inside each group, so your hands and eyes learn where things are.
- **Big targets, few choices** — large buttons, a handful of groups, Command + 1–9 to jump.
- **Spelling doesn't matter** — search forgives typos, swapped letters and sound-alike spelling.
- **Dyslexia-friendly text** — rounded sans-serif, larger size, extra letter spacing, no SHOUTING
  capitals (shown as normal words), soft off-white text instead of harsh pure white.

### Laptop keys

```
 W E   T Y U   O P        ← black keys
A S D F G H J K L ; '     ← white keys (A = C)
Z / X  octave down / up      C / V  softer / harder      Space  sustain
```

## Build it yourself (optional, for techy friends)

Needs Apple's free developer tools. In Terminal, inside this folder: `./install.sh` (remove with `./uninstall.sh`).

## Good to know

- **Play Keys** asks for **Accessibility** permission the first time — switch on *Giosound Launcher* in the list that opens.
- Your groups and settings live in `~/Library/Application Support/GioLauncher/settings.json`.
- Groups are defined in `Sources/Groups.swift` — add your own apps' names there.
- The trackpad pinch uses a private macOS framework. Apple's own Apps grid is closed
  automatically when you pinch, so you keep all your normal gestures.

## ⚠️ Disclaimer

Giosound Launcher is a free, experimental test version, provided **"as is"**, with **no warranty
of any kind**. By downloading or using it you agree that you use it **at your own risk**.
Giosound and the contributors are **not responsible** for any damage, crashes, lost work,
lost data, lost sessions or presets, hardware or software problems, or any other loss that
may come from using it. Save your work and keep backups.

It opens and plays third-party apps and plugins that we did not make — problems inside those
are up to their makers. It uses a private macOS feature to read the trackpad, which Apple may
change at any time. Giosound Launcher is not made by, endorsed by or connected with Apple or
any plugin or AI company named here; all names and trademarks belong to their owners.

Found a bug? Open an **Issue** on this page and tell us what you clicked.

## License

MIT — free to use, change and share.

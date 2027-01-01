# Mothlight & Moonlight — KolibriOS Cyberdeck Diaries 🌙🦋✨

Two standalone, zero-dependency **Markdown diary journals** written in pure 32-bit x86 assembly (**FASM**) for **KolibriOS** — built to turn an old Gateway netbook into an instant-on, distraction-free writing cyberdeck that saves portable `.MD` entries straight to a FAT32 USB stick!

* **Mothlight (`mothlight/`)** — Night-garden edition with an animated flapping **Luna Moth**, pale moon-blossoms, golden fireflies, and 100% original procedural vector art (70 KB binary).
* **Moonlight (`moonlight/`)** — Silver Millennium edition featuring **7 golden 90s Sailor Moon moon-locket cameos** + an animated **Legendary Silver Crystal (Ginzuishou)** lotus, 5 Inner Senshi mood charms, and a Moon Prism save starburst (139 KB binary).
* **Cyberdeck Installer (`cyberdeck/`)** — One-step GRUB + `kolibri.img` + `AUTORUN.DAT` setup script to boot straight into KolibriOS on a dual-booted netbook.

More tech projects & creative work: **[sarahs-spark.com/techwork](https://sarahs-spark.com/techwork)**

---

## Screenshots

### Mothlight — Night-Garden Edition (Ivory Parchment & Rich Markdown)
![Mothlight v3 Ivory Theme](screenshots/mothlight_ivory.png)

### Mothlight — Midnight Theme & Floating 16-Emoji Picker
![Mothlight v3 Night Theme and Emoji Picker](screenshots/mothlight_night_emojis.png)

### Moonlight — Silver Millennium Edition (Sakura Theme & Emoji Picker)
![Moonlight v3 Sakura Theme](screenshots/moonlight_sakura.png)

### Moonlight — Midnight Starlight & Luna at the Retro PC
![Moonlight v3 Midnight Starlight](screenshots/moonlight_night.png)

### Moonlight — 7 Golden Moon-Locket Cameos (`Ctrl+G` or Click the Locket)
![Moonlight 7 Sailor Moon Lockets](screenshots/moonlight_cameos.png)

### In-App 4-Digit PIN Lock (Lantern Seal / Moon Seal)
![Lantern Seal 4-Digit PIN Setup](screenshots/mothlight_pin_setup.png)

---

## Shared Features (100% Feature Parity in Both Apps!)

| Feature | How to Use | Details |
| :--- | :--- | :--- |
| **Standard Markdown (`.MD`)** | Automatic on save | Saves each day as `YYYY-MM-DD.MD` (and seamlessly reads legacy `YYYY-MM-DD.TXT` entries) — opens cleanly in Obsidian, VS Code, or GitHub! |
| **Bold, Italic, Underline, Strike, Highlight** | `Ctrl+B`, `Ctrl+I`, `Ctrl+U`, `Ctrl+X`, `Ctrl+Y` or click `B I U S H` | Live-rendered **bold**, *slanted italic*, __underline__, ~~strikethrough~~, and theme-aware ==highlights== right on the page. |
| **6 Jewel Ink Colors** | Click the 6 color dots | Inserts `{pink}`, `{blue}`, `{red}`, `{green}`, `{gold}`, or `{purple}` … `{/}` with light- & dark-theme tuned ink palettes. |
| **16 Colorful Inline Emojis** | `Ctrl+E` or click `Emoji` | Crisp 14×14 anti-aliased sprites (`🌙✨💖🌸⭐🐱🦋☀️🌧️☁️☕🎵😊🥺😴💎`), single-backspace deletion, saved as **real UTF-8 emojis** in `.MD`! |
| **USB-First + Late-Plug Support** | Automatic | Auto-detects `/usbhd0/1` .. `/usbhd3/1` and saves to `/diary/`. Lets you write even before plugging in the USB stick, creates `/diary` on plug-in, and guards existing entries against accidental overwrite. *(Override anytime with `mothlight /path/to/folder`.)* |
| **Expand / Fullscreen Mode** | `Ctrl+F`, Maximize button, or `Expand`/`Cozy` | Dynamically expands from a cozy `720×440` window to fill full netbook/desktop screens (`1024×600` .. `1280×800`) with wider paper and 17+ writing lines. |
| **4 Paper Themes** | `Ctrl+D` or click theme under `Today` | **Mothlight:** `Ivory`, `Night`, `Sage`, `Mist` · **Moonlight:** `Ivory`, `Night`, `Sakura`, `Moon` |
| **Animated Mascot / Gallery** | `Ctrl+G` or click mascot | **Mothlight:** Luna Moth ↔ Night Lantern Crest · **Moonlight:** 7 Sailor Moon lockets + Legendary Silver Crystal |
| **In-App 4-Digit PIN Lock** | `Lock` / `PIN` (`Ctrl+L` / `Ctrl+O`) | Instant privacy veil plus built-in Set, Confirm, Change, and Remove 4-digit PIN (stored as `diary/SEAL.TXT` on the USB stick). |
| **Astronomical Moon & Moods** | Left dial + 5 bottom charms | Real Julian-day lunar phase calculation and 5 clickable mood charms that color-code each day on the calendar. |
| **Writing Extras** | `Ctrl+K`, `Ctrl+Z`, `Ctrl+P`, `Ctrl+T`, `Ctrl+S` | 12-hour timestamp insertion, Undo/Redo, 8 nightly reflection prompts, live word count, and 8-second autosave. |

---

## Repository Structure

```text
├── mothlight/                  # Mothlight v3 (100% original procedural art)
│   ├── mothlight               # Pre-built 70 KB KolibriOS MENUET01 binary
│   ├── mothlight.asm           # Pure FASM 32-bit x86 source
│   ├── mothlight_font.bin      # Baked EB Garamond bitmap font (SIL OFL)
│   ├── emojis.bin              # 16 supersampled 14x14 RGBA inline emojis
│   └── FONT_LICENSE.txt        # SIL Open Font License
├── moonlight/                  # Moonlight v3 (Sailor Moon cyberdeck edition)
│   ├── moonlight               # Pre-built 139 KB KolibriOS MENUET01 binary
│   ├── moonlight.asm           # Pure FASM 32-bit x86 source
│   ├── moonlight_cameos.bin    # 7 circular 96x96 256-color anime lockets
│   ├── mothlight_font.bin      # Baked EB Garamond bitmap font
│   ├── emojis.bin              # 16 inline color emojis
│   └── FONT_LICENSE.txt
├── cyberdeck/                  # Dual-boot Gateway cyberdeck installer scripts
│   ├── install_cyberdeck.sh    # Sets KolibriOS default in GRUB + auto-launch
│   └── sync_kolibri_img.sh     # Optional rdsave USB sync helper
├── screenshots/                # Rendered screenshots of both diaries
└── diary.asm / generate.py     # Earlier KolibriOS diary prototype
```

---

## Building from Source

Requires [FASM](https://flatassembler.net/) (works on Linux, Windows, or right inside KolibriOS):

```bash
# Build Mothlight v3
cd mothlight
fasm -m 65536 mothlight.asm mothlight

# Build Moonlight v3
cd ../moonlight
fasm -m 65536 moonlight.asm moonlight
```

---

## License & Credits

* Created by Sarah Zerpa — **[sarahs-spark.com/techwork](https://sarahs-spark.com/techwork)**
* Typography uses **EB Garamond** by Georg Duffner under the **SIL Open Font License** (`FONT_LICENSE.txt`).
* All Mothlight vector artwork and the 16 inline pixel emojis are original assets. Moonlight is a personal fan-themed edition referencing classic 1990s *Sailor Moon* artwork.

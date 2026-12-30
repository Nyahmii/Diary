# Mothlight Diary for KolibriOS 🌙🦋

A cozy, standalone **night-garden Markdown journal** written in pure 32-bit x86 assembly (**FASM**) for **KolibriOS** — zero external libraries, 70 KB total binary, with baked-in **EB Garamond** typography, an animated luna moth, astronomical moon-phase dial, 16 colorful inline emojis, and rich live Markdown styling!

---

## Screenshots

### Ivory Parchment — Rich Markdown, Jewel Ink Colors & Inline Emojis
![Mothlight v3 Ivory Theme](screenshots/mothlight_ivory.png)

### Midnight Night-Garden Theme & Floating 16-Emoji Picker
![Mothlight v3 Night Theme and Emoji Picker](screenshots/mothlight_night_emojis.png)

### Lantern Seal — In-App 4-Digit PIN Lock
![Mothlight v3 Lantern Seal PIN Setup](screenshots/mothlight_pin_setup.png)

---

## Features

* **Pure x86 FASM for KolibriOS** — single self-contained `mothlight` executable (~70 KB), zero external DLLs or runtime dependencies.
* **Standard Markdown (`.MD`) Diary Files** — saves each day as `YYYY-MM-DD.MD` (and still reads legacy `YYYY-MM-DD.TXT` files seamlessly), ready to open directly in **Obsidian**, **VS Code**, **GitHub**, or any Markdown editor!
* **Live Rich Formatting Ribbon & Hotkeys:**
  * `Ctrl+B` / `B` — **Bold** (`**text**`)
  * `Ctrl+I` / `I` — *Slanted Italic* (`*text*`)
  * `Ctrl+U` / `U` — __Underline__ (`__text__`)
  * `Ctrl+X` / `S` — ~~Strikethrough~~ (`~~text~~`)
  * `Ctrl+Y` / `H` — ==Highlight== (`==text==`, theme-aware!)
  * **6 Jewel Ink Colors** — clickable color dots (`{pink}`, `{blue}`, `{red}`, `{green}`, `{gold}`, `{purple}` … `{/}`)
* **16 Colorful Inline Emojis (`Ctrl+E` or `Emoji` button):**
  * Renders crisp 14×14 anti-aliased color sprites right inside your sentences and saves them as **real UTF-8 emojis** (`🌙✨💖🌸⭐🐱🦋☀️🌧️☁️☕🎵😊🥺😴💎`) in your `.MD` files!
* **USB-First Portable Storage (with Late-Plug Auto-Detection):**
  * Automatically scans `/usbhd0/1` .. `/usbhd3/1` and saves entries to `/diary/YYYY-MM-DD.MD` while the app stays installed on the KolibriOS machine.
  * Plugging in the USB stick *after* launching Mothlight automatically creates `/diary`, loads calendar dots, and protects existing entries from accidental overwrite.
  * Optional manual folder override: `mothlight /hd0/1/mydiary`
* **Expand / Fullscreen Cyberdeck Mode (`Ctrl+F`, Maximize button, or `Expand`/`Cozy`):**
  * Dynamically resizes from a cozy `720×440` window up to full netbook/desktop screens (`1024×600` .. `1280×800`) with wider paper and more writing lines.
* **4 Paper Themes (`Ctrl+D` or click theme name under `Today`):** `Ivory`, `Night`, `Sage`, and `Mist`.
* **Animated Night-Garden Mascot (`Ctrl+G` or click mascot):** Toggle between the animated flapping **Luna Moth** and the **Night-Garden Moon Crest**, paired with an astronomical moon-phase dial and 5 clickable mood charms (`Sparkling`, `Glowing`, `Blooming`, `Foggy`, `Rainy`).
* **In-App 4-Digit PIN Lock (`Lock` / `PIN` / `Ctrl+L` / `Ctrl+O`):** Instant privacy veil plus built-in Set / Change / Remove 4-digit PIN (stored as `diary/SEAL.TXT` on your USB stick).
* **Extras:** 12-hour timestamp insertion (`Ctrl+K`), Undo/Redo (`Ctrl+Z`), 8 nightly reflection prompts (`Ctrl+P`), live word count, and 8-second autosave.

---

## Building from Source

Requires [FASM](https://flatassembler.net/) (works on Linux, Windows, or right inside KolibriOS):

```bash
cd mothlight
fasm -m 65536 mothlight.asm mothlight
```

The pre-built KolibriOS binary is also included at `mothlight/mothlight`.

---

## License & Credits

* Typography uses **EB Garamond** by Georg Duffner under the **SIL Open Font License** (see `mothlight/FONT_LICENSE.txt`).
* All Mothlight vector graphics and inline pixel emojis are original procedural/hand-crafted assets.

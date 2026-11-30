# WordLens

Double-click any word and see its meaning right where you're reading.

WordLens comes in two versions:

- **Chrome extension**: works on any webpage. Shows pronunciation (with audio), part of speech, definitions and examples.
- **Mac app**: works in almost any app (PDFs, Notes, Mail, Safari…). Uses the built-in macOS dictionary, so it works offline.

## Chrome extension

### Install
1. Download this repo (green **Code** button → **Download ZIP**, then unzip it), or `git clone` it.
2. Open `chrome://extensions` in Chrome.
3. Turn on **Developer mode** (top right).
4. Click **Load unpacked** and select the `chrome-extension` folder.

### Use
- Double-click a word on any webpage to see its meaning.
- Click elsewhere, scroll, or press **Esc** to close the popup.
- Click the WordLens toolbar icon to turn it on or off.

Definitions come from the free [Free Dictionary API](https://dictionaryapi.dev/), so an internet connection is needed. It doesn't run on Chrome's built-in PDF viewer or `chrome://` pages.

## Mac app

Requires macOS 12+ and the Xcode Command Line Tools (`xcode-select --install`).

### Install
1. Download or clone this repo.
2. In Terminal, from the repo folder, run:
   ```bash
   bash build.sh
   ```
3. Open `WordLens.app` (you can move it to your Applications folder).
4. When asked, allow **Accessibility** access in **System Settings → Privacy & Security → Accessibility**, then quit and reopen WordLens. It needs this to read the word you double-clicked.

### Use
- Look for the 📖 icon in the menu bar.
- Double-click any word in almost any app to see its meaning.
- Use the menu bar icon to turn it on/off or quit.
- To start it automatically, add it under **System Settings → General → Login Items**.

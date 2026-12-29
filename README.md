# ONLYOFFICE Desktop Add-ons

Small, optional add-ons for **ONLYOFFICE Desktop Editors** on Linux (Flatpak). They add a few Word-style conveniences without rebuilding or repackaging the app, and one command removes them again.

> Unofficial. Not made, endorsed or supported by ONLYOFFICE. All six add-ons are plain JavaScript injected into the app's own web pages.

## What you get

| Add-on | What it does | Where |
|---|---|---|
| **Mini toolbar** | A floating formatting bar appears when you select text: font, size, bold, italic, underline, highlight, font colour, lists, format painter. Follows the light or dark theme. | Document editor |
| **Autoscroll** | Middle-click anywhere in the document to scroll by moving the mouse, like in a browser or Word. | Document editor |
| **Find / Replace buttons** | Labelled **Find** and **Replace** buttons on the Home tab, in place of the small icon-only Replace and Select-all buttons. They do the same as Ctrl+F and Ctrl+H. | Document editor |
| **Excel border presets** | Adds Excel's extra presets to the border dropdown, in Excel's order: Thick outside borders, then Bottom double border, Thick bottom border, Top and bottom border, Top and thick bottom border and Top and double bottom border (the usual total-row styles). Nothing already in the menu is changed. They use the border colour chosen in the same menu. | Spreadsheet editor |
| **Ribbon wheel** | Scroll the mouse wheel over the ribbon's tab row to switch tabs. | All editors |
| **Interface font** | Sets the interface font to Google Sans Flex. Sizes stay the same; your document text is not affected. | All editors and the Home screen |

## Screenshots

> The images below are renderings made by running the real add-on code on a stand-in page styled like the editor. Replace them with real screenshots of your own install whenever you like.

### Floating mini toolbar
Select text and a Word-style formatting bar appears next to it. It follows the light or dark theme.

<p>
  <img src="screenshots/mini-toolbar-light.png" alt="Mini toolbar on selected text, light theme" width="49%">
  <img src="screenshots/mini-toolbar-dark.png" alt="Mini toolbar on selected text, dark theme" width="49%">
</p>

### Find and Replace on the Home tab
Labelled buttons instead of the small Replace and Select-all icons.

![Home tab with Find and Replace buttons](screenshots/find-replace-buttons.png)

### Excel border presets (Spreadsheet editor)
Thick outside borders and the total-row styles, in Excel's order.

<p>
  <img src="screenshots/border-menu-light.png" alt="Border menu with Excel presets, light theme" width="49%">
  <img src="screenshots/border-menu-dark.png" alt="Border menu with Excel presets, dark theme" width="49%">
</p>

### Interface font
Google Sans Flex across the ribbon, menus and panels. Sizes are unchanged and document text is not affected.

![Ribbon using Google Sans Flex](screenshots/ui-font.png)

### Middle-click autoscroll
Middle-click and move the mouse; the anchor icon shows where autoscroll started.

![Autoscroll anchor icon in the Document editor](screenshots/autoscroll.png)

## Using the add-ons

- **Mini toolbar:** appears after you select text by dragging, double-clicking or shift-clicking. It hides when you type, scroll or press Esc.
- **Autoscroll:** middle-click to start, then move the mouse away from the anchor icon; the further you go, the faster it scrolls. Click again, press Esc or any key, or use the wheel to stop. You can also hold the middle button, drag, and release.
- **Ribbon wheel:** scroll up or down over the tab names (File, Home, Insert...) to move between tabs.
- **Find / Replace:** click the buttons on the Home tab, at the far right.

## Requirements

- Linux with the **ONLYOFFICE Desktop Editors Flatpak** (`org.onlyoffice.desktopeditors`).
- `sudo` access (the Flatpak is usually installed system-wide).
- For the font add-on: the **Google Sans Flex** font installed on your computer. Check with `fc-list | grep -i "google sans"`. Without it the interface falls back to your system font.

Developed and used on ONLYOFFICE 10.0.0, x86_64, system-wide Flatpak. Other versions and architectures should work if the app's page layout is unchanged, but are untested.

## Install

Download `onlyoffice-addons.sh`, then:

```
sudo bash onlyoffice-addons.sh
```

Close ONLYOFFICE completely and open it again.

To leave some add-ons out, list their names in `SKIP`:

```
sudo SKIP="font autoscroll" bash onlyoffice-addons.sh
```

Names: `toolbar`, `autoscroll`, `find`, `border`, `ribbon`, `font`. A skipped add-on is also removed if it was installed before.

## Remove

```
sudo bash onlyoffice-addons.sh remove
```

This puts the app's pages back exactly as they were.

## After an ONLYOFFICE update

An update replaces the app's files and removes the add-ons. Just run the install command again. If something stops working after an update, the app's page layout may have changed; open an issue with the new version number and which feature broke.

## What the script changes

For each editor it writes small `.js` files next to the editor's `index.html`, and adds one `<script src="...">` line per add-on to `index.html` and `index_loader.html`. The Home screen's `index.html` gets the font add-on. Nothing else in the app is touched. Re-running the script never adds a line twice. Flatpak files are replaced by writing a new file, never edited in place.

For a non-Flatpak install, point the script at the app folder:

```
sudo ONLYOFFICE_DIR=/opt/onlyoffice/desktopeditors bash onlyoffice-addons.sh
```

## Limits

- Only the web part of the app can be changed. The window frame, the document tab strip, native dialogs (such as "save changes?"), fullscreen and Wayland behaviour are native and cannot be changed by a script.
- The mini toolbar and the Find / Replace labels are English only.
- The mini toolbar, autoscroll and Find / Replace buttons are Document editor only; the border item is Spreadsheet editor only.
- The editor's engine keeps one text selection, so Ctrl+click multi-selection of separate words cannot be added this way.
- The Find / Replace label text and the font name can be changed by editing the `.js` files the script writes (or the script itself before running it).

## Troubleshooting

- **Nothing changed:** make sure ONLYOFFICE was fully closed (not just the document window) before reopening.
- **"Could not find the editors":** the Flatpak may be installed per-user; try `flatpak info --show-location org.onlyoffice.desktopeditors` and pass that folder as `ONLYOFFICE_DIR`.
- **Font looks unchanged:** the font is probably not installed; see Requirements.
- **A feature misbehaves:** run `sudo SKIP="name" bash onlyoffice-addons.sh` to turn just that one off, and open an issue.

## Credits and license

Licensed under **AGPL-3.0** (see `LICENSE`), the same licence as ONLYOFFICE's open-source code. ONLYOFFICE is a trademark of its owner; this project is independent and not affiliated with it.

# Kobo-style patches for KOReader

<img src="assets/banner.png" alt="kobo-koreader-patches">

A set of small [KOReader](https://github.com/koreader/koreader) user patches. Together they make reading on a Kobo, manga especially, feel more like Kobo's own reader:

- **Note:** This is almost entirely made with Claude. 

| Patch | What it does |
|---|---|
| [`2-center-tap-menu.lua`](patches/2-center-tap-menu.lua) | **Reading bars.** Tap the middle of the page to show a toolbar at the top and a panel with a progress bar at the bottom, as in the stock Kobo reader. |
| [`2-kobo-light-swipe.lua`](patches/2-kobo-light-swipe.lua) | **Brightness and warmth.** Drag up or down on the left side of the page for brightness, and on the right side for warmth. The light changes live as you drag. |
| [`2-manga-pinch-zoom.lua`](patches/2-manga-pinch-zoom.lua) | **Kobo-style pinch zoom** for manga, comics and PDFs. Spread or pinch to zoom, drag to move around, and turn the page to return to the full page. |
| [`2-manga-mode.lua`](patches/2-manga-mode.lua) | **Manga mode.** Dithering for smoother screentones, plus a full e-ink refresh every 4 pages against ghosting. It's on automatically for manga and comics. |
| [`2-chapter-titles.lua`](patches/2-chapter-titles.lua) | **Series in chapter titles.** Downloaded chapters titled only "Ch.7" are shown as "Series – Ch.7" in the library, history and reading bars. |

The patches are independent: install only the ones you want. They work best together, though. For example, the Manga button on the reading bars switches manga mode on and off.

Tested on a **Kobo Clara Colour** (firmware 4.46) with **KOReader v2026.07.1**. They should work on any touchscreen device running a recent KOReader, but nothing else has been tried.

---

## Installing

User patches are plain `.lua` files that KOReader loads when it starts. You don't need to change or rebuild KOReader itself.

1. **Find KOReader's folder on your device.** Connect the e-reader to your computer over USB.

   | Device | KOReader folder |
   |---|---|
   | Kobo | `.adds/koreader/` (a hidden folder at the root of the Kobo drive) |
   | Kindle | `koreader/` |
   | PocketBook | `applications/koreader/` |
   | Android | `koreader/` in internal storage |

   On a Kobo, `.adds` starts with a dot, so your file manager may hide it. Turn on "show hidden files" (<kbd>Ctrl</kbd>+<kbd>H</kbd> in most Linux file managers, <kbd>Cmd</kbd>+<kbd>Shift</kbd>+<kbd>.</kbd> on a Mac).

2. **Create a `patches` folder** inside it if there isn't one already. On a Kobo:

   ```
   .adds/koreader/patches/
   ```

3. **Copy the patch files you want** from this repo's [`patches/`](patches/) folder into it. Keep the file names as they are. The leading `2-` tells KOReader to load the patch at the right moment during start-up.

4. **Eject the device safely** and unplug it.

5. **Restart KOReader.** Open the top menu, go to the last tab → *Exit* → **Restart KOReader**, or exit and reopen KOReader. The patches are active from then on.

### Checking a patch loaded

Each patch writes a line to KOReader's log when it loads. Open `crash.log` in the KOReader folder on the device and search for `patch loaded`:

```
INFO  Applying patch: ./patches/2-center-tap-menu.lua
INFO  center-tap-menu (overlay) patch loaded
```

If a patch hits an error, KOReader skips it and keeps running. The error appears in the same log.

### Turning patches off, or removing them

- **Switch off without deleting:** top menu → 🛠 (the *Tools* tab) → *More tools* → **Patch management**. Untick a patch and restart KOReader. KOReader renames the file to `….lua.disabled`, and ticking it again turns it back on.
- **Remove completely:** delete the file from the `patches` folder and restart KOReader.

None of the patches change KOReader's own files, so removing one returns KOReader to normal.

---

## What each patch does

### Reading bars: `2-center-tap-menu.lua`

Tap the **middle of the page** (the centre third) while reading. Two bars appear around the page, which stays visible between them:

<table align="center">
  <tr>
    <td align="center" width="50%"><img src="images/reading-bars-2.jpg" alt="Reading bars open over a black-and-white manga page"></td>
    <td align="center" width="50%"><img src="images/reading-bars-1.jpg" alt="Reading bars open over a light novel cover"></td>
  </tr>
  <tr>
    <td align="center"><b>Manga</b>: page 95 of 201, bookmarked, with <i>Manga: on</i>. The chapter buttons are greyed out because this volume has no chapter list.</td>
    <td align="center"><b>Light novel</b>: the chapter name under the title, chapter marks on the progress bar and the pages left in the chapter. <i>Back</i> is greyed out until you jump somewhere.</td>
  </tr>
</table>

**Top bar**
- **Library**: closes the book and returns to the library.
- **Contents**: opens the table of contents.
- **Book title and current chapter**.
- **Bookmark**: the star is filled when this page is bookmarked; tap it to add or remove the bookmark.
- **Display**: KOReader's bottom settings menu (zoom, view mode, contrast…).
- **Menu**: KOReader's full menu.

**Bottom panel**
- **Progress bar**, with the current page on the left and the total on the right. Small marks show where chapters start. **Tap anywhere on the bar, or drag along it, to jump there.** The bars stay open so you can keep adjusting.
- **Progress line**, for example "47% read · 12 pages left in chapter".
- **Back**: returns to where you were before jumping, like the stock reader's back button. It's greyed out until you've jumped.
- **Prev chapter / Next chapter**: greyed out in books without chapters, which includes most manga.
- **Pages**: page thumbnails, handy for finding a scene in manga.
- **Go to page**: type in a page number.
- **Manga: on / off**: switches [manga mode](#manga-mode-2-manga-modelua) for this book. It needs the manga mode patch and is greyed out in novels.

Tap anywhere outside the bars, or swipe, to close them. The screen does a full refresh as they close, to clear e-ink ghosting.

**Unchanged:** tapping the left or right side still turns pages, and so do sideways swipes. In novels, tapping a link or a highlight in the middle of the page opens it instead of the bars.

**Also included:** swiping down from the top-left or top-right *corner* no longer opens KOReader's menu. Only a swipe down from the **middle** of the top edge does, so you won't open it by accident.

> **Tip:** to stop a *tap* at the top or bottom of the screen opening KOReader's menus, go to ⚙ → *Taps and gestures* → *Activate menu* and pick **With a swipe**. With that and this patch, the reading bars become your main way to get to everything.

### Brightness and warmth: `2-kobo-light-swipe.lua`

While reading:

- **Left side of the page:** drag up for brighter, down for dimmer.
- **Right side of the page:** drag up for warmer light, down for cooler. This needs a device with adjustable warmth.

Each side zone covers 40% of the screen width, so you don't need to hit a thin strip at the very edge. The light changes **live** under your finger, and a drag the full height of the page covers the whole range. When you let go, a small message shows the new level ("Brightness: 45%").

**Unchanged:**
- Sideways swipes still turn pages, and taps aren't affected.
- The strips at the very top and bottom of the screen stay free for the menus.
- When you're zoomed into a page (see pinch zoom) or using continuous scrolling, dragging moves the page instead of changing the light.

This patch only applies while reading. In the library, KOReader's normal edge swipes still work.

### Pinch zoom: `2-manga-pinch-zoom.lua`

Without this patch, pinch and spread in KOReader only change the **font size**, which does nothing on a manga page or a PDF. This patch gives manga, comics and PDFs the zoom from Kobo's own reader:

- **Spread two fingers** to zoom in, by however far your fingers move and centred on where they were. The most it zooms is 6×.
- **Pinch** to zoom out. Pinch close to normal size and it snaps back to the whole page.
- **While zoomed, drag or swipe** to move around the page; swiping doesn't turn it.
- **While zoomed, tap the left or right side** to go back to the whole page and turn the page.
- Zoom isn't saved: reopening a book always shows the whole page.

Novels (EPUB and similar) aren't affected: pinch and spread still change the font size there.

> E-ink screens can't redraw smoothly, so the zoom is applied when you lift your fingers. The stock Kobo reader works the same way.

### Manga mode: `2-manga-mode.lua`

Manga mode makes manga look better on e-ink:

- **Dithering:** screentones and grey shading come out smoother, with less banding. It uses hardware dithering where the device supports it, which includes all recent Kobos, and software dithering otherwise.
- **Full refresh every 4 pages:** clears the ghosting that dark manga pages leave behind, without flashing on every page turn.

It switches on **automatically** for manga, comics and PDFs, and stays off for novels. You can switch it off or on for each book with the **Manga** button on the reading bars, and the choice is remembered per book. The normal refresh rate comes back when you close the book.

### Series in chapter titles: `2-chapter-titles.lua`

Manga chapters downloaded with plugins like [Rakuyomi](https://github.com/hanatsumi/rakuyomi) often carry only the chapter as their title, so your library fills up with entries called "Ch.1", "Ch.2", "Ch.1"… from different series.

This patch fixes the display: when a book's title is **only a chapter or episode number** and the file also names its **series**, the title is shown as

```
March Comes in Like a Lion – Ch.7
```

- It applies wherever KOReader shows a title: the library, history, the book's info, the reading bars and [SimpleUI](https://github.com/doctorhetfield-cmd/simpleui.koplugin).
- It recognises titles such as `Ch.7`, `Chapter 12`, `Ep. 3`, `#5`, a bare number like `12.5`, `Oneshot`, `Extra`, and any single word followed by a number, like `Night 2` or `Act 3: The Fall`.
- **Normal books are left alone:** a title like "3-gatsu no Lion, Vol. 1" or "The Black Swordsman" isn't changed, and neither is a title that already contains the series name.
- Files aren't modified; only what KOReader displays changes.

> **Tip: Rakuyomi downloads in your library.** Rakuyomi saves chapters in a hidden folder (`.adds/koreader/rakuyomi/downloads` on a Kobo), which KOReader's library doesn't show. To see them there, open Rakuyomi → *Settings* → **Chapter storage path** and pick a visible folder, such as a new `Rakuyomi` folder at the root of the device. Move any chapters you already downloaded into it, including the hidden `.posters` folder and each chapter's `.sdr` folder (that holds your reading progress). Rakuyomi keeps working as before.

> **Chapters you already have:** KOReader remembers titles it has read before, so older chapters may keep showing "Ch.1". To refresh them, long-press the file in the library → *Refresh cached book information*, or open the chapter once.

---

## Troubleshooting

| Problem | What to check |
|---|---|
| Nothing changed after copying the files | Did you restart KOReader? Are the files directly inside `patches/`, not in a subfolder? Did they keep their `.lua` extension? |
| A patch doesn't seem to load | Search `crash.log` for its name. Also check *Patch management* to make sure it isn't unticked. |
| The reading bars show "Reading menu error" | Send the message and the `center-tap-menu` lines from `crash.log` to whoever maintains your copy. |
| Brightness drag does nothing | Make sure you're inside a book, not the library. Start the drag on the left 40% of the page, away from the very top and bottom. |
| Pinch zoom does nothing | It only works in manga, comics and PDFs. In novels pinch changes the font size, which is intended. |
| A chapter still shows only "Ch.1" | The file must name its series (most Rakuyomi and Suwayomi downloads do). For chapters added before the patch, refresh the cached book information (see above). |

## Updating KOReader

User patches live outside KOReader's program files, so they survive KOReader updates. A big KOReader update can occasionally change something a patch relies on. If that happens, KOReader skips the patch and logs an error rather than crashing. Switch the patch off in *Patch management* until it has been updated.

## Credits

Made by [SailorMaya](https://github.com/SailorMaya) together with [Claude](https://claude.com/claude-code) (Anthropic), which wrote much of the code.

## License

Copyright © 2026 SailorMaya. Licensed under the [GNU Affero General Public License v3.0](LICENSE), the same license as KOReader itself.

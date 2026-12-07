# Differ

A Mac-native diff viewer and generator, written in Swift and SwiftUI. It replaces the Tauri app in `../differ-old`.

## What works today

- **Text diffs** between two files, two folders, or pasted text: unified or side-by-side layout, word-level highlights, ignore whitespace/case, 3/10/whole-file context, line wrapping.
- **Patches**: open or paste any `git diff` / `diff -u` output (renames, new/deleted files, binary markers, quoted paths).
- **Export**: save or copy the comparison as a unified diff that `git apply` and `patch` accept.
- **Images** (PNG, JPEG, HEIC, WebP, AVIF, TIFF, GIF, BMP, ICO, SVG, camera RAW): side by side, swipe, onion skin, and a pixel-difference heatmap with tolerance and changed-area outline. In side-by-side mode, a card on each image (next to the centre divider) lists that image's values for only the properties (EXIF, TIFF, GPS, IPTC, colour profile, PNG text…) that differ.
- **PDFs**: page by page, with every image mode (side by side, swipe, onion skin, difference) on rendered pages, and a page list marking which pages changed, were added or were removed. Pages are matched by their text, so an inserted page doesn't make every later page differ. A **Text** view diffs the extracted text, page by page. Differing document properties (title, author, producer, page count…) appear in the metadata cards. Password-protected PDFs aren't supported.
- **Binary files**: a summary of both sizes, and a **Compare as Hex** button for side-by-side hex and ASCII dumps of both files. Changed, inserted and removed bytes are highlighted, identical stretches are folded, and inserted or removed bytes are lined up so the rest of the file doesn't show as changed (files up to 64 MB).
- **Folders**: four columns: each folder's files on the outside, the chosen pair's contents in the middle. Picking a file on the left pairs it with the same path on the right; any right-hand file can be picked to compare against instead.
- **Space in Finder**: select exactly two files or folders and press Space to compare them side by side in a floating panel instead of Quick Look; any other selection still opens Quick Look. Quick Look extensions only ever receive one file, so Differ watches for Space itself: it needs **Accessibility** and **Automation → Finder** permission (Settings → Finder), and only works while Differ is running (turn on **Open Differ at login** to keep it available).
- **Finder Quick Action**: select two files or folders, right-click, and choose **Quick Actions → Compare in Differ**. A floating quick-compare panel opens with the older file on the left; Space or Esc closes it, **Open in Differ** moves it to a full window.
- **Quick Look for patches**: pressing Space on a `.diff` or `.patch` file in Finder shows it as a coloured diff (side by side when the window is wide enough). Differ also appears in **Open With** for patch files.
- **Links**: `differ://compare?left=<path>&right=<path>` and `differ://patch?file=<path>` open the quick-compare panel.
- **Command line**: the `differ` tool inside the app (`Differ.app/Contents/Helpers/differ`; **Settings → Git → Install** links it into your PATH) compares two paths or opens a patch in a window: `differ [--wait] [--left-name NAME] [--right-name NAME] LEFT [RIGHT]`, or `differ --git [REV [REV]]` for a repository (see Repository mode). With `--wait` it returns when the window closes.
- **Merging**: a three-way merge view for conflicts. Changes made on only one side (or the same on both) merge automatically; each conflict shows both sides with **Use ours/theirs**, both in either order, the original, or **Edit…** by hand. **Save** writes the file and closes; **Cancel Merge** leaves it conflicted. Side names come from git (the current branch and the incoming one).
- **Git and Tower**: **Settings → Git → Set Up** makes Differ git's `difftool` and `mergetool` (`differ --merge BASE LOCAL REMOTE MERGED`, which exits 0 only when the merge is saved). `git difftool -d main feature` shows two branches (or commits) in the folder comparison. **Add to Tower** lists Differ among Tower's diff and merge tools; choose it in Tower's settings under Integration and use **Perform Directory Diff** to compare whole commits and branches.
- **Repository mode**: **Compare Revisions…** on the start screen picks a git repository and two revisions (the working tree, the staged files, HEAD, any branch, remote branch or tag, or a recent commit) and shows the files that differ in the folder comparison. Menus in the toolbar change either revision in place. From a shell, `differ --git` compares HEAD with the working tree; `differ --git main`, `differ --git main feature` or `differ --git main..feature` pick the revisions, `--staged` compares with the staged files instead, and `--repo PATH` names another repository. Files from commits are read from git only when opened.
- **Links**: `differ://open?left=<path>&right=<path>` opens a comparison window, as the `differ` tool does.

## Layout

| Path | What |
| --- | --- |
| `Package.swift`, `Sources/DifferKit` | The engine, no UI: line diff (Myers via `CollectionDifference`), inline word diff, unified diff parser and writer, three-way merge, text decoding, image loading, pixel and metadata diff, byte-level hex diff, PDF text and page rendering with page matching, folder comparison, git revision listing. |
| `Tests/DifferKitTests` | Swift Testing suite for the engine. |
| `App/project.yml`, `App/Differ` | The SwiftUI app (XcodeGen project), grouped by feature: `App`, `Welcome`, `Comparison`, `FolderCompare`, `QuickCompare`, `TextDiff`, `ImageCompare`, `PDFCompare`, `HexDiff`, `Merge`, `Git`, `Finder`, `Shared`. |
| `App/CompareAction` | The Finder Quick Action extension: sends the selection to the app as a `differ://` link. |
| `App/DifferTool` | The `differ` command-line tool, embedded in the app's `Contents/Helpers`. |
| `App/PatchPreview` | The Quick Look preview extension for `.diff` and `.patch` files; reuses the app's text diff views. |

## Building

```bash
swift test
```

```bash
cd App && xcodegen generate && xcodebuild -project Differ.xcodeproj -scheme Differ -configuration Debug -derivedDataPath build build
```

The app is at `App/build/Build/Products/Debug/Differ.app`. Its extensions are signed with the Apple Development identity of team `6ZKL3ZKFLP` (set in `project.yml`); macOS only loads extensions that are signed. After building somewhere new, open the app once (or run `pluginkit -a` on the `.appex` files) so Finder and Quick Look pick them up. The Xcode project is generated, so it isn't committed: edit `App/project.yml` instead.

Requires macOS 15 or later and Xcode 26+.

## Credits

- **App icon** (`art/icon/`, `App/Differ/Assets.xcassets/AppIcon.appiconset`): generated with OpenAI GPT Image through Codex,
  then shaped into the macOS icon grid. `differ-icon-alternative.png` (side-by-side panes) is an unused second option.

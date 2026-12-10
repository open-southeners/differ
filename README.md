<p align="center">
  <img src="art/icon/differ-icon.png" width="128" height="128" alt="Differ app icon">
</p>

<h1 align="center">Differ</h1>

<p align="center">
  A Mac-native diff viewer and generator, written in Swift and SwiftUI.
</p>

<p align="center">
  <img src="docs/images/repository.png" width="760" alt="Repository mode: two commits picked in the toolbar, each side's files in the outer columns, and a side-by-side diff of the selected file with word-level highlights">
</p>

<table align="center">
  <tr>
    <td><img src="docs/images/image-swipe.png" width="375" alt="Image comparison in swipe mode: the generated icon on the left and the finished icon on the right, with each image's size and format and the share of pixels that changed"></td>
    <td><img src="docs/images/merge.png" width="375" alt="The three-way merge view: changes from each branch merged automatically and one conflict with both sides, Use main, Use feature/high-contrast and Edit… buttons"></td>
  </tr>
</table>

Compare files, folders, images, PDFs and git revisions, resolve merge conflicts, and read patches, from the app, Finder or the command line.

Differ compares everything on your Mac and never uploads anything. It reads git repositories with the system's `git` (`/usr/bin/git`, from Xcode or its command line tools) and can become git's `difftool` and `mergetool`, and Tower's.

## Installation

Download `Differ-X.Y.Z.zip` from the [latest release](https://github.com/open-southeners/differ/releases/latest), unzip it and move **Differ** to Applications. Releases are signed with Developer ID and notarized by Apple.

To use the `differ` command, open **Settings → Git → Install**, which links the tool inside the app into your `PATH`. **Settings → Git → Set Up** makes Differ git's `difftool` and `mergetool`.

Requires macOS 15 or later.

## Features

### Text
- Two files, two folders' files, or pasted text, in a **unified** or **side-by-side** layout
- Word-level highlights inside changed lines
- **Syntax highlighting** with tree-sitter, in diffs, merges and the Quick Look preview, for Swift, C, C++, C#, Go, Rust, Java, Kotlin, JavaScript, TypeScript (and JSX/TSX), Python, Ruby, PHP, Lua, Bash, HTML, CSS, JSON, YAML and TOML. Turn it off under **Options** or in Settings → Comparison
- Ignore whitespace or case; 3 lines, 10 lines or the whole file as context; line wrapping

### Patches
- Open or paste any `git diff` / `diff -u` output: renames, new and deleted files, binary markers, quoted paths
- **Export**: save or copy any comparison as a unified diff that `git apply` and `patch` accept
- **Quick Look for patches**: Space on a `.diff` or `.patch` file in Finder shows it as a coloured diff, side by side when the window is wide enough. Differ also appears in **Open With** for patch files

### Images
- PNG, JPEG, HEIC, WebP, AVIF, TIFF, GIF, BMP, ICO, SVG and camera RAW
- **Side by side**, **swipe**, **onion skin**, and a pixel **difference** heatmap with a tolerance and an outline of the changed area
- In side by side, a card on each image lists only the properties that differ (EXIF, TIFF, GPS, IPTC, colour profile, PNG text…)

### PDFs
- Page by page, with every image mode on the rendered pages
- A page list marking which pages changed, were added or were removed. Pages are matched by their text, so an inserted page doesn't make every later page differ
- A **Text** view that diffs the extracted text, page by page
- Differing document properties (title, author, producer, page count…) in the metadata cards
- Password-protected PDFs aren't supported

### Binary files
- Both sizes at a glance, and **Compare as Hex** for side-by-side hex and ASCII dumps (files up to 64 MB)
- Changed, inserted and removed bytes are highlighted and identical stretches are folded
- Inserted or removed bytes are lined up, so the rest of the file doesn't show as changed

### Folders
- Four columns: each folder's files on the outside, the chosen pair's contents in the middle
- Picking a file on the left pairs it with the same path on the right; any right-hand file can be picked to compare against instead

### Repository mode
- **Compare Revisions…** on the start screen picks a git repository and two revisions: the working tree, the staged files, HEAD, any branch, remote branch or tag, or a recent commit
- The files that differ open in the folder comparison; menus in the toolbar change either revision in place
- Files from commits are read from git only when opened

### Merging
- A three-way merge view for conflicts. Changes made on only one side (or the same on both) merge automatically
- Each conflict shows both sides, with **Use ours/theirs**, both in either order, the original, or **Edit…** by hand
- **Save** writes the file and closes; **Cancel Merge** leaves it conflicted. Side names come from git (the current branch and the incoming one)

### Finder
- **Space in Finder**: select exactly two files or folders and press Space to compare them in a floating panel instead of Quick Look; any other selection still opens Quick Look. Quick Look extensions only ever receive one file, so Differ watches for Space itself: it needs **Accessibility** and **Automation → Finder** permission (Settings → Finder) and works while Differ is running (turn on **Open Differ at login** to keep it available)
- **Quick Action**: select two files or folders, right-click and choose **Quick Actions → Compare in Differ**. The quick-compare panel opens with the older file on the left; Space or Esc closes it, **Open in Differ** moves it to a full window

### Command line
- `differ [--wait] [--left-name NAME] [--right-name NAME] LEFT [RIGHT]` compares two paths, or opens a patch, in a window
- `differ --git` compares HEAD with the working tree; `differ --git main`, `differ --git main feature` or `differ --git main..feature` pick the revisions, `--staged` compares with the staged files instead, and `--repo PATH` names another repository
- With `--wait` it returns when the window closes, as git and editors expect
- The tool is at `Differ.app/Contents/Helpers/differ`

### Git and Tower
- **Settings → Git → Set Up** makes Differ git's `difftool` and `mergetool` (`differ --merge BASE LOCAL REMOTE MERGED`, which exits 0 only when the merge is saved)
- `git difftool -d main feature` shows two branches or commits in the folder comparison
- **Add to Tower** lists Differ among Tower's diff and merge tools; choose it in Tower's settings under Integration and use **Perform Directory Diff** to compare whole commits and branches

### Links
- `differ://open?left=<path>&right=<path>` opens a comparison window, as the `differ` tool does
- `differ://compare?left=<path>&right=<path>` and `differ://patch?file=<path>` open the quick-compare panel

## Building

The Xcode project is generated by [XcodeGen](https://github.com/yonaskolb/XcodeGen) and is gitignored. Regenerate it after changing `App/project.yml`, and edit that file instead of the project.

```bash
# Install XcodeGen if needed
brew install xcodegen

# Generate the project and build
cd App && xcodegen generate && xcodebuild -project Differ.xcodeproj -scheme Differ -configuration Debug -derivedDataPath build build
```

The app is at `App/build/Build/Products/Debug/Differ.app`. Its extensions are signed with the Apple Development identity of team `6ZKL3ZKFLP` (set in `project.yml`; use your own team to build them), since macOS only loads extensions that are signed. After building somewhere new, open the app once (or run `pluginkit -a` on the `.appex` files) so Finder and Quick Look pick them up.

Requires Xcode 26 or later.

### Running tests

```bash
swift test
```

The tests cover the engine with Swift Testing: line and word diffs, the unified diff parser and writer, three-way merging, text decoding, image and metadata diffs, hex alignment, PDF page matching, folder comparison, and reading revisions from real scratch git repositories.

### Releasing

Every push and pull request runs the tests and a Release build (GitHub Actions, `Build`). To release, set `MARKETING_VERSION` in `App/project.yml`, then push an annotated tag of that version: its message is the release notes.

```bash
git tag -a 0.1.0 -m "First release" && git push origin 0.1.0
```

The `Release` workflow signs the app with Developer ID, notarizes it, publishes `Differ-<version>.zip` on GitHub and announces it on the Telegram channel (not for prereleases such as `0.2.0-beta.1`). It needs the `APPLE_CERTIFICATE`, `APPLE_CERTIFICATE_PASSWORD`, `APPLE_TEAM_ID` and `APPLE_NOTARY_KEY_BASE64` secrets and the `APPLE_NOTARY_KEY_ID` and `APPLE_NOTARY_ISSUER_ID` variables (an App Store Connect API key for notarization), plus `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHAT_ID` for the announcement. `scripts/sign-and-notarize.sh` does the signing and can run locally (`SKIP_NOTARIZE=1` to only sign).

## Architecture

```
Finder / differ tool / links → Differ app → ComparisonSession → DifferKit (engine) → views
```

- **DifferKit** — the engine, a Swift package with no UI, shared by the app and its extensions and tested on its own.
  - **`TextDiffer`** / **`InlineDiffer`** — line diffs (Myers, through `CollectionDifference`) and word-level diffs inside changed lines; `SideBySide` pairs them into rows.
  - **`UnifiedDiffParser`** / **`UnifiedDiffWriter`** — read any `git diff` / `diff -u` output into a `Patch`, and write comparisons back out.
  - **`ThreeWayMerge`** — splits base, ours and theirs into `MergeChunk`s, merging one-sided changes and marking conflicts.
  - **`ImageDiffer`** / **`ImageMetadata`** — loads every image format through ImageIO, builds the difference heatmap, and lists the properties that differ.
  - **`PDFPageAligner`** — matches pages of two PDFs by their text, so inserted and removed pages line up.
  - **`HexDiffer`** — byte-level diff that aligns insertions and removals, with identical stretches folded.
  - **`FolderComparer`** — pairs two folders' files by path and sorts out which differ.
  - **`GitRepository`** — lists refs and recent commits and compares two `GitRevision`s. Files from commits are read lazily (`LazyFiles`); paths from git are checked so none can leave their folder, and revisions are passed after `--end-of-options`.
- **DifferSyntax** — syntax highlighting with [tree-sitter](https://tree-sitter.github.io) through SwiftTreeSitter: `SyntaxLanguage` picks a grammar from the file name, `SyntaxHighlighter` runs the grammar's highlight query, and `DiffSyntax` / `MergeSyntax` map the colours onto diff and merge lines (each side parsed whole when the files are at hand, hunk by hunk for a patch). Both packages ship as one `DifferEngine` framework that the app and the Quick Look extension share.
- **Differ app** — SwiftUI, grouped by feature (start screen, comparison, folders, quick compare, text, images, PDFs, hex, merge, git, Finder).
  - **`ComparisonSession`** — one window's comparison: its two sources (paths, pasted text, a patch or two revisions) and the items to show.
  - **`LaunchRequest`** / **`ToolRequest`** — turn `differ://` links, the Finder extension and the `differ` tool's requests into windows. Links that open a merge or run git carry a `ToolToken`, so only the installed tool can start them.
  - **`FinderSpaceInterceptor`** — watches for Space in Finder with two items selected and opens the quick-compare panel instead of Quick Look.
- **`differ` tool** — the command-line tool embedded in the app's `Contents/Helpers`. It validates its arguments (and revisions, with `git rev-parse`), hands them to the app as a link, and with `--wait` waits for the window to close.
- **CompareAction** — the Finder Quick Action extension; sends the selection to the app as a `differ://` link.
- **PatchPreview** — the Quick Look extension for `.diff` and `.patch` files; reuses the app's text diff views.

## Contributing

Bug reports, feature requests and pull requests are welcome on [GitHub Issues](https://github.com/open-southeners/differ/issues). Please run `swift test` and build the app before opening a pull request.

## License

Differ is released under the [MIT License](LICENSE).

Syntax highlighting uses [tree-sitter](https://github.com/tree-sitter/tree-sitter), [SwiftTreeSitter](https://github.com/ChimeHQ/SwiftTreeSitter) (BSD 3-Clause) and the tree-sitter grammars of each language and their highlight queries (MIT); CSS, JavaScript, Lua, Python and YAML are kept in `Sources/Grammars`. Their licences are in [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt), which the app also bundles; regenerate it with `scripts/generate-third-party-notices.py` after changing a dependency.

The app icon's glyph (`art/icon/differ-glyph-source.png`) was generated with OpenAI GPT Image through Codex and composed in Apple's Icon Composer (`App/Differ/AppIcon.icon`).

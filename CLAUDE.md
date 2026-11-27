# disk-catalog

A native macOS app that catalogs external drives so their contents can be searched
and browsed while the drives are disconnected. Personal replacement for
DiskCatalogMaker. Owner: Bruno (GitHub: zelomac).

## Working with Bruno
- Bruno is not a developer. Explain in plain, short terms. One step at a time.
- Conversation with Bruno: Portuguese. Code, UI, comments, commits, docs: English.
- Do the technical work yourself (write, build, run, fix). Ask Bruno only for things
  that need him: plugging in a drive, testing the UI, approving a permission.
- Build in small increments. Each increment must build and run before the next.
- Never delete or modify files on cataloged drives. The app only reads them.

## Hard constraints
- Fully independent: no Claude, no network, no accounts, no third-party packages.
- Apple frameworks only: Swift, SwiftUI, Foundation, system SQLite (libsqlite3).
- Built with Command Line Tools only (no Xcode project required).
  Swift 6.4, macOS 27, Apple Silicon. Ship a universal binary (arm64 + x86_64).
- Must transfer to a new Mac by copying the .app and the catalog file.

## Stack and build
- Swift Package Manager executable target, SwiftUI App lifecycle.
- `build.sh` at repo root: builds release for both archs, merges with `lipo`,
  assembles `DiskCatalog.app` (Info.plist, icon), ad-hoc signs (`codesign -s -`),
  outputs to `dist/`. Bruno installs by copying to /Applications.
- Minimum macOS target: 14 (keeps the app usable on older Macs).

## Data
- One SQLite file: `~/Library/Application Support/DiskCatalog/catalog.sqlite`.
  (Not in Documents: iCloud sync can corrupt SQLite.)
- App menu item "Show Catalog in Finder" to reveal it for backup or transfer.
- Tables:
  - `volumes`: id, uuid (volumeUUIDString), name, capacity, used, format,
    scanned_at, item_count, note.
  - `items`: id, volume_id, parent_id, name, path (relative to volume root),
    is_dir, size, modified_at, created_at, ext.
  - FTS5 virtual table on item names for fast search.
- Identify drives by volume UUID so a renamed drive maps to its catalog.
- Re-scan replaces a volume's items inside one transaction.

## Scanning
- List mounted external volumes from /Volumes (skip the boot volume and
  system/hidden volumes).
- Walk with FileManager.enumerator + URLResourceValues (size, dates, isDirectory).
- Skip: .Spotlight-V100, .fseventsd, .Trashes, .TemporaryItems, .DocumentRevisions-V100.
- Run off the main thread, show progress (items counted, current folder),
  allow cancel. Batch inserts (e.g. 5,000 per transaction).
- Handle permission errors per folder: log and continue.

## Version 1 scope
1. Sidebar: cataloged volumes (name, size, last scan, online/offline dot).
2. "Catalog Drive…": choose a mounted volume, scan it.
3. Search across all volumes by name, filter by extension, results show
   volume + path + size + date.
4. Browse a volume's folder tree (works offline).
5. Re-scan and delete a volume's catalog (delete asks for confirmation).
6. "Reveal in Finder" when the drive is mounted.

Later, not now: thumbnails, media metadata, CSV export, duplicate finder.

## Git
- Init a git repo. Small, clear commits in English.
- .gitignore: .build/, dist/, *.sqlite.
- Push to GitHub (zelomac/disk-catalog) only when Bruno asks.

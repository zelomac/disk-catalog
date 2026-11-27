# Disk Catalog

A small native macOS app that catalogs your external drives, so you can search and
browse their contents even when the drives are not connected.

By zelomac.

## Features

- **Catalog a drive.** Choose a connected drive and the app reads its folders and
  files (read-only: nothing on the drive is ever changed).
- **Search all drives at once** by any part of a name, with an optional
  extension filter (for example `jpg cr2`).
- **Browse folders offline.** See what's on a drive while it sits in a drawer.
- **Connected or not:** a green dot marks the drives that are plugged in.
- **Reveal in Finder** when the drive is connected.
- **Re-scan** a drive to update its catalog, or delete a catalog you no longer need.

No account, no internet connection, no third-party code. Just Apple frameworks.

## Install

1. Download `DiskCatalog-<version>.zip` from the
   [latest release](https://github.com/zelomac/disk-catalog/releases/latest).
2. Double-click the zip, then drag **DiskCatalog.app** into your **Applications** folder.
3. Open it. The first time, macOS will say it can't check the app for malicious
   software, because it is not notarized by Apple. To open it anyway:
   - Open **System Settings → Privacy & Security**, scroll down, and click
     **Open Anyway** next to the Disk Catalog message. Confirm with **Open**.
   - You only need to do this once.

Requires macOS 14 or later. Runs on Apple Silicon and Intel Macs.

## Use

- Click **+** (Catalog Drive…) in the toolbar and choose a connected drive.
- Select a drive in the sidebar to browse it. Double-click a folder to open it.
- Type in **Search all drives** to find files across every catalog.
- Right-click a drive in the sidebar to **Re-scan**, **Reveal in Finder**, or
  **Delete Catalog…**.

## Your data

Everything lives in one file:

```
~/Library/Application Support/DiskCatalog/catalog.sqlite
```

Use **Disk Catalog → Show Catalog in Finder** to find it. To move to a new Mac,
copy the app and this file (quit the app first).

## Build from source

You only need Apple's Command Line Tools (no Xcode project):

```bash
xcode-select --install
git clone https://github.com/zelomac/disk-catalog.git
cd disk-catalog
./build.sh
```

The app is built into `dist/DiskCatalog.app` as a universal binary
(Apple Silicon + Intel).

## License

MIT © zelomac. See [LICENSE](LICENSE).

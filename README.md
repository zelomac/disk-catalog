# Disk Catalog

A small native macOS app that catalogs your external drives, so you can search and
browse their contents even when the drives are not connected.

By zelomac.

## Features

- **Catalog a drive.** Choose a connected drive and the app reads its folders and
  files (read-only: nothing on the drive is ever changed).
- **Search all drives at once** by any part of a name, with an optional
  extension filter (for example `jpg cr2`).
- **Browse offline** in a list (folders open in place) or in Finder-style columns,
  with Size, Free, Kind, Tags and Modified. Folders show their total size.
- **Inspector** panel with the details of any drive, folder or file, and your own
  comments on each drive.
- **Drive kind** (USB HD, SSD, SD card…), guessed from the connection and editable.
- **Drive icons and Finder tags** are kept, so you see them even offline.
- **Connected or not:** a green dot marks the drives that are plugged in.
- **Activity panel:** when you plug in a drive, a small floating panel offers to
  Rescan it (cataloged drives) or Scan / Scan and Eject it (new drives). It can be
  turned off per drive or in Settings.
- **Menu bar icon:** the app keeps watching for drives with its window closed.
  Settings can also open it at login.
- **Batch Scan** several connected drives in a row.
- **The Mac's own disk** can be cataloged too (system and cloud folders are skipped).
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

The app and your catalogs are kept apart. All the information about all your
drives lives in one folder:

```
~/Library/Application Support/DiskCatalog/
```

The Library folder is hidden in the Finder. The easy way to get there is
**Disk Catalog → Show Catalog in Finder**, which selects the `catalog.sqlite` file.

### Move to another Mac

Copying only the app gives you an empty app on the new Mac. Bring the catalog folder too:

1. **Quit Disk Catalog** (⌘Q) so everything is written to disk.
2. Copy to an external drive:
   - **DiskCatalog.app** from your Applications folder;
   - the whole **DiskCatalog** folder shown by *Show Catalog in Finder*. Copy the
     folder, not just the file: it may hold helper files ending in `-wal` and `-shm`.
3. On the new Mac:
   - put the app in **Applications**;
   - in the Finder, choose **Go → Go to Folder…**, type
     `~/Library/Application Support/`, and paste the **DiskCatalog** folder there.
4. Open the app. Every drive is back in the sidebar and search works right away.

Drives are recognized by their internal volume ID, not by the Mac, so the green
"connected" dot keeps working on the new Mac. The new Mac may ask you to approve
the first launch again (see [Install](#install)).

### Back up

That same **DiskCatalog** folder is all you need to back up. If you lose it, you
would have to catalog every drive again.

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

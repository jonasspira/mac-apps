# Folio

Folio keeps a visual library of file and folder references on your Mac. It runs as a standalone SwiftUI app on Apple silicon with macOS 14 or later. It uses no browser, server, or network services.

## Install

Download Folio.zip from the Folio release on GitHub. Unzip it and drag Folio.app to Applications. Folio supports Apple silicon and macOS 14 or later. The app is locally signed and is not notarized by Apple. On first launch, macOS may block it. If so, open System Settings → Privacy & Security and select Open Anyway for Folio, then confirm.

## Start a library

1. Double-click Folio.app.
2. Drag files and folders from Finder onto the board or a collection. You can also click Choose files or press Command+O.
3. Click a reference to give it a display name, notes, tags or several collections. Click the magnifying glass to select the original in Finder. Click the copy icon for its full path.

Folder drops add a single reference. Folio never walks your folders or reads your Markdown text. Dropping the same path into another collection adds a membership. Removing references changes the library only.

Switch between Board and List. Board can group by collection, tag, filename or location. Search includes names, paths, notes, descriptions, tags and collections. Select lets you copy several paths, one per line. Right-click a reference for more actions. Use Edit → Undo last library change to undo the most recent saved change during the current session.

## Use an existing browser library

In Folio.html, use Backup & restore → Download backup. In Folio.app, click Import library and choose the JSON file. Review the counts before replacing your library. Folio reads browser backups from versions 3 and 4. For an older Markdown Library Starter backup, import it into the browser version and export it again first.

References first added in the browser may have only a name. Use Choose original in the reference details and save to link each one. If a file moves later, choose the original again. Folio does not guess locations or track moves.

## Local storage

The library lives in `~/Library/Application Support/Folio/Library.json`. Use Export backup to save a private copy of your paths and notes. File contents are never included. The browser and Mac libraries are independent after import.

## Build locally

On an Apple silicon Mac with Xcode command line tools, run `./build.sh` from this folder. Open `build/Folio.app`. The build signs locally and does not install or replace anything in Applications. Run `./test.sh` for temporary-file tests.

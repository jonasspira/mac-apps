# Folio

Folio keeps a visual library of file and folder references on your Mac. It runs as a standalone SwiftUI app on Apple silicon with macOS 14 or later. It uses no browser, server, or network services.

## Install

Download [Folio.zip](https://github.com/jonasspira/mac-apps/releases/download/folio-v2.0.0/Folio.zip). Unzip it, quit any running copy of Folio, and drag Folio.app to Applications. Double-click Folio to launch. The app requires Apple silicon and macOS 14 or later.

Folio is signed locally and has no Apple notarization. If your work Mac removes the download or blocks the app, share the [release page](https://github.com/jonasspira/mac-apps/releases/tag/folio-v2.0.0) with IT for an approved installation method.

## Start a library

1. Double-click Folio.app.
2. Drag files and folders from Finder onto the board or a collection. You can also click Choose files or press Command+O.
3. Click a reference to preview its Markdown text in the side panel. Choose Edit details to give it a display name, purpose, notes, tags or several collections. Click the magnifying glass to select the original in Finder. Click the copy icon for its full path.

Folder drops add a single reference. Folio previews the selected Markdown file as read-only text (up to 96 KB). Folder references stay closed. Preview text stays out of backups. Dropping the same path into another collection adds a membership. Removing references changes the library only.

Switch between Board and List. Board can group by collection, tag, filename or location. Search includes names, paths, notes, descriptions, tags and collections. Select lets you copy several paths, one per line. Right-click a reference for more actions. Use Edit → Undo last library change to undo the most recent saved change during the current session.

## Version 2

Collections carry their chosen color across the board. Files with matching names show distinguishing folder labels. Select one and expand the list of matching files to switch between them. Use the purpose field to explain each file’s job or add a Jira issue key.

Open Markdown activity in the sidebar for a library-wide log. Filter by date, file, tag or purpose and click Copy for Jira. The inspector’s Change log shows one file. Folio saves the first known modification time separately. Later changes to that timestamp appear in the log, which uses local time. Checks run about every five seconds while the library window is open. Saves between checks can coalesce, and reopening can recover only the latest modification time. Timestamps do not measure time spent working.

To update an installed v1, quit Folio, then replace Folio.app with the new copy. The new app opens the same local library and upgrades its format on save. Export a backup before switching if you plan to return to v1. Version 2 backups include recorded timestamps.

## Use an existing browser library

In Folio.html, use Backup & restore → Download backup. In Folio.app, click Import library and choose the JSON file. Review the counts before replacing your library. Folio reads browser backups from versions 3 and 4. For an older Markdown Library Starter backup, import it into the browser version and export it again first.

References first added in the browser may have only a name. Use Choose original in the reference details and save to link each one. If a file moves later, choose the original again. Folio does not guess locations or track moves.

## Local storage

The library lives in `~/Library/Application Support/Folio/Library.json`. Use Export backup to save a private copy of your paths and notes. File contents are never included. The browser and Mac libraries are independent after import.

## Build locally

The release also includes [just the Folio source](https://github.com/jonasspira/mac-apps/releases/download/folio-v2.0.0/Folio-2.0.0-source.zip). Unzip it to get the Folio folder.

On an Apple silicon Mac with Xcode command line tools, run `./build.sh` from this folder. Open `build/Folio.app`. The build signs locally and does not install or replace anything in Applications. Run `./test.sh` for temporary-file tests.

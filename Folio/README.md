# Folio

Folio keeps a visual library of file and folder references on your Mac. Preview Markdown, group files into collections and reveal originals in Finder.

## [Download Folio 3.1.0 for Mac (.dmg)](https://github.com/jonasspira/mac-apps/releases/download/folio-v3.1.0/Folio.dmg)

Requires an Apple silicon Mac running macOS 14 or later. Install directly in Finder.

1. If you’re upgrading, quit Folio first. To keep a pre-upgrade copy of your library, choose **Export backup** before you quit.
2. Double-click **Folio.dmg** in Downloads.
3. Drag **Folio** onto the **Applications** shortcut in the window that opens. Choose **Replace** if you’re upgrading.
4. Eject **Folio** in Finder, then open **Folio** from Applications. It opens your existing library automatically.

This build is signed locally and Apple hasn’t notarized it. If macOS asks for approval, see [Apple’s guidance on opening downloaded apps](https://support.apple.com/en-us/102445). On a managed Mac, contact IT if the download or installation is blocked.

## Collection colors

Choose **Edit collection** from the collection’s **…** menu. Select one of 30 **Fixed colors** to keep that collection’s color across all five themes, or choose **Theme colors** to follow the active theme. Click **Save**. Fixed colors travel with your library backup.

## New in Folio 3

- Choose **Theme** for Default, Midnight, Ember, Forest or Graphite. Each has a dark background. Appearance and smart collections are saved on this Mac.
- Open **Shared files** to see references in multiple collections. Click the colored dots to open **Map**. Zoom with the slider, click a collection to focus, or click a file to preview it. Collection labels in the inspector open that collection.
- Choose **Copy discovery prompt** and paste it into an assistant with access to your project. Choose **AI Discovery → Paste results → Review**. Select verified new paths and a destination collection. The suggestion column is advisory. Existing references are skipped. The assistant can report only what it can access. Folio stores purpose, scope, tool tags, project and the reported import locally.
- Open **Instruction hierarchy** or enable **Rules** in Map to explore potential instructions. Folio uses tracked parent folders, Global scope tags and reported imports. These links are hints. Actual rules depend on the assistant and workspace.
- **Smart collections** saves a rule for a filename, path, tag, tool tag or number of days since modification. Use **Missing files** and **Show in Finder** to reconnect unavailable Markdown references. **Last 7 days** uses the latest known modification time.
- In the inspector, use **Formatted** for headings, bullets and inline styling or **Compare** to read two files side by side. Press **Command+K** for commands, collections and files. **Command+F** focuses search.
- **Copy for Jira** groups observed saves by day, project and issue. Add a tag like `Project: Atlas` and a key like `DOC-123` in tags or purpose. The parent folder supplies the default project.

## Start a library

1. Double-click Folio.app.
2. Drag files and folders from Finder onto the board or a collection. You can also click Choose files or press Command+O.
3. Click a reference to preview its Markdown text in the side panel. Choose Edit details to give it a display name, purpose, notes, tags or several collections. Click the magnifying glass to select the original in Finder. Click the copy icon for its full path.

Folder drops add a single reference. Folio previews the selected Markdown file as read-only text (up to 96 KB). Folder references stay closed. Preview text stays out of backups. Dropping the same path into another collection adds a membership. Removing references changes the library only.

Switch between Board and List. Board can group by collection, tag, filename or location. Search includes names, paths, notes, descriptions, tags and collections. Select lets you copy several paths, one per line. Right-click a reference for more actions. Use Edit → Undo last library change to undo the most recent saved change during the current session.

## Activity and backups

Collections carry their chosen color across the board. Files with matching names show distinguishing folder labels. Select one and expand the list of matching files to switch between them. Use the purpose field to explain each file’s job or add a Jira issue key.

Open Markdown activity in the sidebar for a library-wide log. Filter by date, file, tag or purpose and click Copy for Jira. The inspector’s Change log shows one file. Folio saves the first known modification time separately. Later changes to that timestamp appear in the log, which uses local time. Checks run about every five seconds while the library window is open. Saves between checks can coalesce, and reopening can recover only the latest modification time. Timestamps do not measure time spent working.

Folio upgrades the library format on save. Version 2 backups include recorded timestamps.

## Use an existing browser library

In Folio.html, use Backup & restore → Download backup. In Folio.app, click Import library and choose the JSON file. Review the counts before replacing your library. Folio reads browser backups from versions 3 and 4. For an older Markdown Library Starter backup, import it into the browser version and export it again first.

References first added in the browser may have only a name. Use Choose original in the reference details and save to link each one. If a file moves later, choose the original again. Folio does not guess locations or track moves.

## Local storage

The library lives in `~/Library/Application Support/Folio/Library.json`. Use Export backup to save a private copy of your paths and notes. File contents are never included. The browser and Mac libraries are independent after import.

## Build from source (optional)

The release also includes [just the Folio source](https://github.com/jonasspira/mac-apps/releases/download/folio-v3.1.0/Folio-3.1.0-source.zip). Unzip it to get the Folio folder.

On an Apple silicon Mac with Xcode command line tools, run `./build.sh` from this folder. Open `build/Folio.app`. The build signs locally and does not install or replace anything in Applications. Run `./test.sh` for temporary-file tests.

To package an existing build for distribution, run `./package-dmg.sh` from this folder. It creates `build/Folio.dmg` with the app and an Applications shortcut.

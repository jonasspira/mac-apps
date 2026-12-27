# Folio

Read the parent AGENTS.md. This is a native SwiftUI and AppKit library of local references. Keep the app independent of browsers, servers, network services, Terminal launchers and third-party packages. Target Apple silicon and macOS 14+.

- Sources/Library.swift defines the Folio JSON format, grouping, search and duplicate handling. Read browser versions 3 and 4 and native format 5. Preserve the first known modification time separately from later observations.
- Sources/Store.swift handles atomic saves, drops, backup panels, the pasteboard and Finder selection. Preview only the selected Markdown document as bounded read-only text. Track modification times of referenced Markdown files. Never edit the source items or scan directories. Treat a dropped folder as one reference. Never infer a path from a filename alone.
- Sources/FileActivity.swift reads previews and file timestamps. Sources/Inspector.swift displays previews, related filenames and activity.
- Sources/Folio.swift, Controls.swift and Editor.swift handle the main window, views and editing. Use native controls and dark-first Atlassian-inspired surfaces with blue, purple, saffron and lime accents.
- Run ./test.sh and ./build.sh in this folder. The scripts use Swift directly. Build output is ignored. Keep personal library data, paths, exports and compiled binaries out of Git.
- The library is stored in the user’s Application Support folder. Use temporary data for tests. Never replace a real library during a test.

- Tools.swift provides themes, maps, smart filters, comparisons, commands and discovery review. Keep AI discovery manual and local. Only add selected verified paths. Build release images with ./package-dmg.sh after ./build.sh.

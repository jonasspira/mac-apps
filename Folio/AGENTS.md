# Folio

Read the parent AGENTS.md. This is a native SwiftUI and AppKit library of local references. Keep the app independent of browsers, servers, network services, Terminal launchers and third-party packages. Target Apple silicon and macOS 14+.

- Sources/Library.swift defines the Folio JSON format, grouping, search and duplicate handling. Keep browser version 3 and 4 backup import compatible.
- Sources/Store.swift handles atomic saves, drops, backup panels, the pasteboard and Finder selection. Never edit the source items or scan directories. Treat a dropped folder as one reference. Never infer a path from a filename alone.
- Sources/Folio.swift, Controls.swift and Editor.swift handle the main window, views and editing. Use native controls and dark-first Atlassian-inspired surfaces with blue, purple, saffron and lime accents.
- Run ./test.sh and ./build.sh in this folder. The scripts use Swift directly. Build output is ignored. Keep personal library data, paths, exports and compiled binaries out of Git.
- The library is stored in the user’s Application Support folder. Use temporary data for tests. Never replace a real library during a test.

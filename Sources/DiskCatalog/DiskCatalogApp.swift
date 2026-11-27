import AppKit
import SwiftUI

@main
struct DiskCatalogApp: App {
    var body: some Scene {
        WindowGroup("Disk Catalog") {
            ContentView()
                .frame(minWidth: 760, minHeight: 420)
        }
        .commands {
            CommandGroup(after: .appInfo) {
                // For backup or moving the catalog to another Mac.
                Button("Show Catalog in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([Database.defaultURL])
                }
            }
        }
    }
}

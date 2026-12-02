import AppKit
import SwiftUI

@main
struct DiskCatalogApp: App {
    // Owned by the app, not the window: drive detection keeps working with the window closed.
    @ViewState private var model = AppModel()

    var body: some Scene {
        Window("Disk Catalog", id: "main") {
            ContentView(model: model)
                .frame(minWidth: 760, minHeight: 420)
        }
        .commands {
            CommandGroup(after: .appInfo) {
                // For backup or moving the catalog to another Mac.
                Button("Show Catalog in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([Database.defaultURL])
                }
            }
            CommandGroup(before: .windowList) {
                Button("Activity") { model.activity.showPanel() }
                    .keyboardShortcut("0", modifiers: [.command, .option])
                Divider()
            }
        }

        Settings {
            SettingsView()
        }

        MenuBarExtra("Disk Catalog", systemImage: "externaldrive") {
            MenuBarMenu(model: model)
        }
    }
}

/// The menu under the menu bar icon.
private struct MenuBarMenu: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Open DiskCatalog") {
            openWindow(id: "main")
            NSApp.activate()
        }
        Button("Activity") { model.activity.showPanel() }
        Divider()
        Button("Quit DiskCatalog") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

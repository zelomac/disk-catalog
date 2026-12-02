import ServiceManagement
import SwiftUI

/// DiskCatalog → Settings…
struct SettingsView: View {
    @AppStorage(ActivityCenter.showOnMountKey) private var showActivityOnMount = true
    @ViewState private var loginStatus = SMAppService.mainApp.status
    @ViewState private var loginError: String?

    var body: some View {
        Form {
            Toggle("Show Activity panel when a drive connects", isOn: $showActivityOnMount)
            Toggle("Open at login", isOn: Binding(
                get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                set: { setOpenAtLogin($0) }
            ))
            if loginStatus == .requiresApproval {
                Text("Allow DiskCatalog in System Settings → General → Login Items.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let loginError {
                Text(loginError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .padding(20)
        .frame(width: 420)
        .onAppear { loginStatus = SMAppService.mainApp.status }
    }

    private func setOpenAtLogin(_ on: Bool) {
        loginError = nil
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            loginError = "Could not change Open at login: \(error.localizedDescription)"
        }
        loginStatus = SMAppService.mainApp.status
    }
}

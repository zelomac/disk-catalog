import SwiftUI

// Since the macOS 27 SDK, `@State` is a macro whose plugin ships only with Xcode.
// With Command Line Tools it fails ("plugin for module 'SwiftUIMacros' not found"),
// so use the underlying property wrapper struct through this alias instead.
typealias ViewState = SwiftUI.State

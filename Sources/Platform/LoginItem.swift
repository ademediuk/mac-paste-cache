import Foundation
import ServiceManagement

@MainActor
public protocol LoginItemControlling: AnyObject {
    var status: LoginItem.Status { get }
    func setEnabled(_ isEnabled: Bool) throws
    func openSystemSettings()
}

/// Launch at login. Works only for the app bundle, not for `swift run`.
@MainActor
public final class LoginItem: LoginItemControlling {
    public enum Status: Sendable, Equatable {
        case disabled
        case enabled
        case requiresApproval
        case unavailable
    }

    public init() {}

    public var status: Status {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return .unavailable }
        switch SMAppService.mainApp.status {
        case .enabled: return .enabled
        case .requiresApproval: return .requiresApproval
        // A never registered app may be reported as not found; registering still works.
        case .notRegistered, .notFound: return .disabled
        @unknown default: return .disabled
        }
    }

    public func setEnabled(_ isEnabled: Bool) throws {
        if isEnabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    public func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

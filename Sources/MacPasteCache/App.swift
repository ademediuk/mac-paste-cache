import AppKit

@main
enum AppEntry {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate(system: .live())
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        // NSApplication holds its delegate weakly.
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}

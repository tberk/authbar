import Foundation

/// What kind of build is running.
enum BuildInfo {
    /// The off-screen documentation renderer runs only with made-up accounts.
    static let isDemoCapture: Bool = {
        #if DEBUG
        ScreenshotMode.outputDirectory != nil
        #else
        false
        #endif
    }()

    /// A local Debug build, which runs as "AuthBar Dev" with its own bundle ID
    /// and Keychain items (`Config/Debug.xcconfig`). The menu bar icon carries a
    /// badge and the About pane says so, so it can't be mistaken for the
    /// installed app. False in screenshot mode: the README images show the app
    /// as people get it.
    ///
    /// The views that use this compile in every configuration, so their text
    /// reaches the string catalog, which is built from a Release build.
    static let isDevelopment: Bool = {
        #if DEBUG
        !isDemoCapture
        #else
        false
        #endif
    }()
}

import Foundation
import Testing
@testable import AuthBar

@MainActor
struct LifecycleTests {
    #if DEBUG
    @Test func timeoutChangesCountExistingIdleTime() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Int.max, forKey: "lockTimeout")
        let settings = AppSettings(defaults: defaults)
        #expect(settings.lockTimeout == 60)
        var now = ContinuousClock.now
        let model = AppModel(settings: settings, now: { now })
        model.enterDemoMode(accounts: [])
        model.surfaceDidAppear(isPanel: true)
        model.surfaceDidAppear()
        model.surfaceDidDisappear(isPanel: true)
        now += .seconds(90)
        settings.lockTimeout = 30
        #expect(model.isUnlocked) // the other window is still open
        model.surfaceDidDisappear()
        now += .seconds(20)
        settings.lockTimeout = 120
        now += .seconds(30)
        settings.lockTimeout = 60
        #expect(model.isUnlocked)
        settings.lockTimeout = 30
        #expect(!model.isUnlocked)
    }

    @Test func openingPanelResetsIdleTime() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var now = ContinuousClock.now
        let model = AppModel(settings: AppSettings(defaults: defaults), now: { now })
        model.enterDemoMode(accounts: [])
        for _ in 0..<2 {
            model.surfaceDidAppear(isPanel: true)
            model.surfaceDidDisappear(isPanel: true)
            now += .seconds(20)
        }
        model.settings.lockTimeout = 30
        #expect(model.isUnlocked)
        model.lock()
    }
    #endif

    @Test func lateCameraPermissionDoesNotRestartScanner() async {
        let scanner = QRScanner()
        for granted in [true, false] {
            await #expect(throws: CancellationError.self) {
                try await scanner.start(requestAccess: {
                    scanner.stop()
                    return granted
                }, onCode: { _ in Issue.record("Unexpected scan") })
            }
            #expect(!scanner.session.isRunning)
            #expect(scanner.session.inputs.isEmpty)
        }
    }

    @Test func deniedPermissionDoesNotConfigureCamera() async {
        let scanner = QRScanner()
        await #expect(throws: QRScanner.ScanError.denied) {
            try await scanner.start(requestAccess: { false }, onCode: { _ in Issue.record("Unexpected scan") })
        }
        #expect(scanner.session.inputs.isEmpty)
    }
}

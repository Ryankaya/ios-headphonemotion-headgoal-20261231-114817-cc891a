import Foundation
import OSLog

/// Small values shared between the player's devices.
@MainActor
protocol CloudStoring: AnyObject {
    /// Called when another device has changed something.
    var onChange: (() -> Void)? { get set }
    func data(_ key: String) -> Data?
    func set(_ data: Data, _ key: String)
}

/// iCloud key-value storage. Without an iCloud account it simply stays local to the device.
@MainActor
final class CloudStore: CloudStoring {
    var onChange: (() -> Void)?
    private let store = NSUbiquitousKeyValueStore.default
    private let log = Logger(subsystem: "com.ryankaya.headgoal", category: "Cloud")
    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: store, queue: .main) { [weak self] note in
            let reason = note.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int ?? -1
            MainActor.assumeIsolated {
                self?.log.notice("iCloud changed (reason \(reason))")
                self?.onChange?()
            }
        }
        let isReady = store.synchronize()
        log.notice("iCloud store ready: \(isReady), values: \(self.store.dictionaryRepresentation.count)")
    }

    func data(_ key: String) -> Data? { store.data(forKey: key) }
    func set(_ data: Data, _ key: String) { store.set(data, forKey: key) }
}

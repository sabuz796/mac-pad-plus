import Combine
import Foundation
import MacPadCore

final class SettingsStore: ObservableObject {
    @Published var settings: AppSettings

    private let url: URL
    private var cancellables = Set<AnyCancellable>()
    private var hasUnsavedChanges = false

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = support.appendingPathComponent("MacPadPlus", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        url = directory.appendingPathComponent("settings.json")
        settings = Self.load(from: url)

        $settings
            .dropFirst()
            .handleEvents(receiveOutput: { [weak self] _ in
                self?.hasUnsavedChanges = true
            })
            .debounce(for: .milliseconds(250), scheduler: RunLoop.main)
            .sink { [weak self] value in
                self?.save(value)
            }
            .store(in: &cancellables)
    }

    /// Saves now, so a quit before the 250 ms debounce keeps the change.
    func flush() {
        // Without a change, a file that failed to load must stay on disk
        // instead of being replaced by the defaults.
        guard hasUnsavedChanges else { return }
        save(settings)
    }

    private static func load(from url: URL) -> AppSettings {
        guard let data = try? Data(contentsOf: url) else {
            return AppSettings()
        }
        do {
            return try JSONDecoder().decode(AppSettings.self, from: data)
        } catch {
            NSLog("MacPad+ settings file could not be read, using defaults: \(error)")
            return AppSettings()
        }
    }

    private func save(_ value: AppSettings) {
        do {
            let data = try JSONEncoder().encode(value)
            try data.write(to: url, options: .atomic)
            hasUnsavedChanges = false
        } catch {
            NSLog("MacPad settings save failed: \(error)")
        }
    }
}

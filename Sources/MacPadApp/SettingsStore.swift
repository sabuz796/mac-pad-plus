import Combine
import Foundation
import MacPadCore

final class SettingsStore: ObservableObject {
    @Published var settings: AppSettings

    private let url: URL
    private var cancellables = Set<AnyCancellable>()

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = support.appendingPathComponent("MacPadPlus", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        url = directory.appendingPathComponent("settings.json")
        settings = Self.load(from: url)

        $settings
            .dropFirst()
            .debounce(for: .milliseconds(250), scheduler: RunLoop.main)
            .sink { [weak self] value in
                self?.save(value)
            }
            .store(in: &cancellables)
    }

    private static func load(from url: URL) -> AppSettings {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return decoded
    }

    private func save(_ value: AppSettings) {
        do {
            let data = try JSONEncoder().encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            NSLog("MacPad settings save failed: \(error)")
        }
    }
}

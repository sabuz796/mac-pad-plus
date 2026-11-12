import Darwin
import Foundation

enum Trace {
    static func log(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        let line = "\(formatter.string(from: Date())) \(message)\n"
        let url = URL(fileURLWithPath: "/tmp/macpad-trace.log")
        if let handle = try? FileHandle(forWritingTo: url) {
            _ = try? handle.seekToEnd()
            _ = try? handle.write(contentsOf: Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: url)
        }
    }
}

final class PrivateFramework {
    private let handle: UnsafeMutableRawPointer?

    init(_ path: String) {
        handle = dlopen(path, RTLD_NOW)
    }

    deinit {
        if let handle {
            dlclose(handle)
        }
    }

    func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle, let pointer = dlsym(handle, name) else {
            return nil
        }
        return unsafeBitCast(pointer, to: T.self)
    }
}

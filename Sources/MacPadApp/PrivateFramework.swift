import Darwin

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

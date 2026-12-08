import Combine
import Foundation
import MacPadCore

final class AppModel: ObservableObject {
    @Published var brightness: Float = 0.5
    @Published var volume: Float = 0.5
    @Published var volumeMuted = false
    @Published var isEnabled = true
    @Published var permissionGranted = false
    @Published var permissionRequested = false
    @Published var gestureAvailable = false
    @Published var lastError: String?
    @Published var lastGestureEdge: Edge?
    @Published var keyboardAvailable = false

    var onRequestPermission: (() -> Void)?
    var onRetryTrackpad: (() -> Void)?
}

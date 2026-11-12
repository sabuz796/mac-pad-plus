import AppKit
import CoreGraphics
import Foundation

// List every window in the menu bar region and who owns it.
let list = CGWindowListCopyWindowInfo([.excludeDesktopElements], CGWindowID(0)) as! [[String: Any]]
let screens = NSScreen.screens
let menuY = (screens.first?.frame.maxY ?? 900)
let menuBarBand = CGRect(x: 0, y: menuY - 40, width: 100000, height: 60)

for window in list {
    guard let boundsDict = window[kCGWindowBounds as String] as? [String: CGFloat] else { continue }
    let rect = CGRect(x: boundsDict["X"] ?? 0, y: boundsDict["Y"] ?? 0,
                      width: boundsDict["Width"] ?? 0, height: boundsDict["Height"] ?? 0)
    // CG window coords are top-left origin; menu bar is near the top.
    guard rect.minY < 60, rect.height < 60, rect.width > 0, rect.width < 400 else { continue }
    let owner = window[kCGWindowOwnerPID as String] as? Int32 ?? -1
    let name = window[kCGWindowOwnerName as String] as? String ?? "?"
    let layer = window[kCGWindowLayer as String] as? Int ?? -1
    print("owner=\(owner) layer=\(layer) name=\(name) x=\(Int(rect.minX)) w=\(Int(rect.width)) h=\(Int(rect.height))")
}

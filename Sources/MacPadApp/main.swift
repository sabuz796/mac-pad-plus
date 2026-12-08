import AppKit

// A shot flag with a missing argument must not fall through to a normal
// launch, which takes over the trackpad.
let shotFlags = ["--panel-shot": 1, "--settings-shot": 2, "--onboarding-shot": 1, "--hud-shot": 1]
for (flag, needed) in shotFlags {
    if let index = CommandLine.arguments.firstIndex(of: flag), index + needed >= CommandLine.arguments.count {
        print("usage: --panel-shot <png> | --settings-shot <png> <tab> | --onboarding-shot <png> [page] | --hud-shot <png> [vertical]")
        exit(1)
    }
}

if CommandLine.arguments.contains("--self-test") {
    exit(SelfTest.run())
}

if let index = CommandLine.arguments.firstIndex(of: "--panel-shot"),
   index + 1 < CommandLine.arguments.count {
    exit(SelfTest.panelShot(to: CommandLine.arguments[index + 1]))
}

if let index = CommandLine.arguments.firstIndex(of: "--settings-shot"),
   index + 2 < CommandLine.arguments.count {
    let tab = Int(CommandLine.arguments[index + 2]) ?? 0
    exit(SelfTest.settingsShot(to: CommandLine.arguments[index + 1], tab: tab))
}

if let index = CommandLine.arguments.firstIndex(of: "--onboarding-shot"),
   index + 1 < CommandLine.arguments.count {
    let page = index + 2 < CommandLine.arguments.count
        ? (Int(CommandLine.arguments[index + 2]) ?? 3)
        : 3
    exit(SelfTest.onboardingShot(to: CommandLine.arguments[index + 1], page: page))
}

if let index = CommandLine.arguments.firstIndex(of: "--hud-shot"),
   index + 1 < CommandLine.arguments.count {
    let vertical = CommandLine.arguments.dropFirst(index + 2).first == "vertical"
    exit(SelfTest.hudShot(to: CommandLine.arguments[index + 1], vertical: vertical))
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

import AppKit
import SheepCore

/// Keeps an app built from a clone current: when GitHub's `main` has moved on, pulls the clone,
/// rebuilds with scripts/bundle.sh into the same place and relaunches. Copies downloaded from a
/// release (no clone recorded in Info.plist) are left alone.
@MainActor
final class Updater {
    nonisolated static let repo = "Snowpile/desktop-sheep"
    static let interval: TimeInterval = 24 * 60 * 60

    private let builtCommit = Bundle.main.object(forInfoDictionaryKey: "DSSourceCommit") as? String
    private let sourceDir = (Bundle.main.object(forInfoDictionaryKey: "DSSourceDir") as? String).map { URL(fileURLWithPath: $0) }
    private var timer: Timer?
    private var busy = false

    /// Checks shortly after launch and then once a day while `enabled` says so.
    func start(enabled: @escaping @MainActor () -> Bool) {
        let first = Timer(timeInterval: 60, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { if enabled() { self?.check(manual: false) } }
        }
        let repeating = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if enabled() { self?.check(manual: false) } }
        }
        RunLoop.main.add(first, forMode: .common)
        RunLoop.main.add(repeating, forMode: .common)
        timer = repeating
    }

    /// `manual` checks (from the menu) say what happened; automatic ones stay quiet unless updating.
    func check(manual: Bool) {
        guard !busy else { return }
        busy = true
        let built = builtCommit, dir = sourceDir
        Task.detached {
            let outcome = await Self.run(built: built, dir: dir)
            await MainActor.run {
                self.busy = false
                self.finish(outcome, manual: manual)
            }
        }
    }

    private enum Outcome: Sendable {
        case upToDate, failed(String), skipped(String), rebuilt(URL)
    }

    private func finish(_ outcome: Outcome, manual: Bool) {
        switch outcome {
        case let .rebuilt(app):
            // Launch the new build through LaunchServices, then quit. A child process would die
            // with this app's launchd job and never start the new build.
            let config = NSWorkspace.OpenConfiguration()
            config.createsNewApplicationInstance = true
            NSWorkspace.shared.openApplication(at: app, configuration: config) { _, error in
                Task { @MainActor in
                    if let error { self.alert("Updated, but couldn't restart", error.localizedDescription) }
                    NSApp.terminate(nil)
                }
            }
        case .upToDate:
            if manual { alert("Desktop Sheep is up to date.") }
        case let .skipped(reason), let .failed(reason):
            if manual { alert("Can't update automatically", reason) }
        }
    }

    private func alert(_ title: String, _ text: String = "") {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }

    // MARK: Off the main thread

    private nonisolated static func run(built: String?, dir: URL?) async -> Outcome {
        guard let latest = await latestCommit() else { return .failed("Couldn't reach GitHub.") }
        var branch: String?, clean = false
        if let dir, FileManager.default.fileExists(atPath: dir.appendingPathComponent(".git").path) {
            branch = shell(["git", "rev-parse", "--abbrev-ref", "HEAD"], in: dir).output
            clean = shell(["git", "status", "--porcelain"], in: dir).output?.isEmpty == true
        }
        switch UpdateCheck.decide(built: built, latest: latest, branch: branch, clean: clean) {
        case .upToDate: return .upToDate
        case let .skip(reason): return .skipped(reason)
        case .update: break
        }
        guard let dir else { return .skipped("No clone recorded.") }
        let app = Bundle.main.bundleURL
        guard app.lastPathComponent == "Desktop Sheep.app" else { return .skipped("The app was renamed or moved out of its build folder.") }
        if shell(["git", "pull", "--ff-only", "origin", "main"], in: dir).status != 0 { return .failed("git pull failed.") }
        if shell(["scripts/bundle.sh", app.deletingLastPathComponent().path], in: dir).status != 0 { return .failed("The rebuild failed.") }
        return .rebuilt(app)
    }

    private nonisolated static func latestCommit() async -> String? {
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(repo)/commits/main")!)
        request.setValue("application/vnd.github.sha", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let sha = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              sha.count == 40 else { return nil }
        return sha
    }

    /// Runs a command in `dir` with a PATH that finds git and swift outside a terminal.
    private nonisolated static func shell(_ args: [String], in dir: URL) -> (status: Int32, output: String?) {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = args
        p.currentDirectoryURL = dir
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin"
        p.environment = env
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return (-1, nil) }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus, String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

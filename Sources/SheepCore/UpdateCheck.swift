/// Whether an app built from a clone should pull and rebuild itself. Pure so the rules can be
/// unit tested; the git and network work lives in the app's `Updater`.
public enum UpdateCheck {
    public enum Decision: Equatable, Sendable {
        case upToDate
        case update
        /// Can't update automatically; the reason is shown when checking from the menu.
        case skip(String)
    }

    /// - Parameters:
    ///   - built: the commit the running app was built from (nil for builds without one).
    ///   - latest: the newest commit on `main` on GitHub.
    ///   - branch: the clone's current branch, nil if the clone is missing.
    ///   - clean: no uncommitted changes in the clone.
    public static func decide(built: String?, latest: String, branch: String?, clean: Bool) -> Decision {
        guard let built, !built.isEmpty else { return .skip("This copy wasn't built from a clone, so it can't update itself.") }
        if built == latest { return .upToDate }
        guard let branch else { return .skip("The folder it was built from is gone.") }
        guard branch == "main" else { return .skip("The clone is on \(branch), not main.") }
        guard clean else { return .skip("The clone has uncommitted changes.") }
        return .update
    }
}

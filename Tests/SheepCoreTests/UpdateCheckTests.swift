import Testing
@testable import SheepCore

@Suite struct UpdateCheckTests {
    @Test func updatesOnlyACleanMainCloneThatIsBehind() {
        #expect(UpdateCheck.decide(built: "a", latest: "b", branch: "main", clean: true) == .update)
        #expect(UpdateCheck.decide(built: "b", latest: "b", branch: "main", clean: true) == .upToDate)
    }

    @Test func leavesOtherCopiesAlone() {
        let cases: [(String?, String?, Bool)] = [(nil, "main", true), ("", "main", true), ("a", nil, true), ("a", "feature", true), ("a", "main", false)]
        for (built, branch, clean) in cases {
            guard case .skip = UpdateCheck.decide(built: built, latest: "b", branch: branch, clean: clean) else {
                Issue.record("expected skip for \(String(describing: built)) \(String(describing: branch)) \(clean)")
                continue
            }
        }
    }
}

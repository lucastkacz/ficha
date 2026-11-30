import Foundation
import Testing

/// Tests the options `make upload` exports the real Ficha's archive with, from
/// the repo's `ExportOptions.plist`: the build it uploads can reach TestFlight's
/// external testers, as Lucas's friend is one (ADR 0048). `make upload` itself
/// runs only on Lucas's Mac, with his team and his account.
struct ExportOptionsTests {
    @Test("make upload's export lets a build reach TestFlight's external testers", .bug(id: 359))
    func aBuildCanReachExternalTesters() throws {
        let data = try Data(contentsOf: RepoText.repo.appending(path: "ExportOptions.plist"))
        let options = try #require(
            try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
            "ExportOptions.plist isn't a dictionary of export options: write it with the keys xcodebuild -help lists.")
        #expect(
            options["testFlightInternalTestingOnly"] == nil,
            """
            ExportOptions.plist keeps each build to TestFlight's internal testers, and Lucas's friend tests Ficha as \
            an external one (ADR 0048): take its testFlightInternalTestingOnly key out, and run the test again.
            """)
    }
}

import XCTest
@testable import Catinder

final class AppConfigurationTests: XCTestCase {
    func testParsesScenarios() {
        XCTAssertEqual(AppConfiguration(environment: ["CATINDER_SCENARIO": "success"]).scenario, .success)
        XCTAssertEqual(AppConfiguration(environment: ["CATINDER_SCENARIO": "loading"]).scenario, .loading)
        XCTAssertEqual(AppConfiguration(environment: ["CATINDER_SCENARIO": "fail-first"]).scenario, .failFirst)
        XCTAssertNil(AppConfiguration(environment: [:]).scenario)
        XCTAssertNil(AppConfiguration(environment: ["CATINDER_SCENARIO": "bogus"]).scenario)
    }

    func testFailFirstOnlyForFailFirstScenario() {
        XCTAssertTrue(AppConfiguration(environment: ["CATINDER_SCENARIO": "fail-first"]).failFirst)
        let others: [[String: String]] = [[:], ["CATINDER_SCENARIO": "success"], ["CATINDER_SCENARIO": "loading"]]
        for environment in others {
            XCTAssertFalse(AppConfiguration(environment: environment).failFirst, "\(environment)")
        }
    }

    func testResetFlag() {
        XCTAssertTrue(AppConfiguration(environment: ["CATINDER_RESET": "1"]).shouldReset)
        XCTAssertFalse(AppConfiguration(environment: [:]).shouldReset)
        XCTAssertFalse(AppConfiguration(environment: ["CATINDER_RESET": "0"]).shouldReset)
    }

    @MainActor
    func testMakeServiceFailFirstThrowsThenMilo() async throws {
        let service = AppConfiguration(environment: ["CATINDER_SCENARIO": "fail-first"]).makeService()
        do {
            _ = try await service.nextCat(breedID: nil)
            XCTFail("expected the first request to fail")
        } catch {}
        let cat = try await service.nextCat(breedID: nil)
        XCTAssertEqual(cat.id, "milo")
    }
}

import XCTest
@testable import Catinder

@MainActor
final class BreedFilterTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: BreedFilterStore!

    override func setUp() async throws {
        suiteName = "BreedFilterTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        store = BreedFilterStore(defaults: defaults)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testBreedIDs() {
        XCTAssertEqual(BreedFilter.allCases.map(\.breedID), [nil, "tabby", "siamese"])
    }

    func testDefaultsToAll() {
        XCTAssertEqual(store.current, .all)
    }

    func testPersistsSelection() {
        store.current = .siamese
        XCTAssertEqual(BreedFilterStore(defaults: defaults).current, .siamese)
    }

    func testResetRestoresAll() {
        store.current = .tabby
        store.reset()
        XCTAssertEqual(store.current, .all)
        XCTAssertEqual(BreedFilterStore(defaults: defaults).current, .all)
    }

    func testUnknownValueFallsBackToAll() {
        defaults.set("persian", forKey: "breedFilter.v1")
        XCTAssertEqual(BreedFilterStore(defaults: defaults).current, .all)
    }
}

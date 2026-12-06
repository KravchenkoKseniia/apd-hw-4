import XCTest
@testable import Catinder

final class BreedFilterTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    @MainActor private lazy var store = BreedFilterStore(defaults: defaults)

    override func setUp() {
        super.setUp()
        suiteName = "BreedFilterTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    @MainActor func testBreedIDs() async {
        XCTAssertEqual(BreedFilter.allCases.map(\.breedID), [nil, "tabby", "siamese"])
    }

    @MainActor func testDefaultsToAll() async {
        XCTAssertEqual(store.current, .all)
    }

    @MainActor func testPersistsSelection() async {
        store.current = .siamese
        XCTAssertEqual(BreedFilterStore(defaults: defaults).current, .siamese)
    }

    @MainActor func testResetRestoresAll() async {
        store.current = .tabby
        store.reset()
        XCTAssertEqual(store.current, .all)
        XCTAssertEqual(BreedFilterStore(defaults: defaults).current, .all)
    }

    @MainActor func testUnknownValueFallsBackToAll() async {
        defaults.set("persian", forKey: "breedFilter.v1")
        XCTAssertEqual(BreedFilterStore(defaults: defaults).current, .all)
    }
}

import XCTest
@testable import Catinder

final class FavoritesStoreTests: XCTestCase {
    private let milo = Cat(id: "milo", breedID: "tabby", breedName: "Tabby", imageName: "cat.fill")
    private let luna = Cat(id: "luna", breedID: "siamese", breedName: "Siamese", imageName: "cat.fill")
    private let leo = Cat(id: "leo", breedID: "tabby", breedName: "Tabby", imageName: "cat.fill")

    private var suiteName: String!
    private var defaults: UserDefaults!
    @MainActor private lazy var store = FavoritesStore(defaults: defaults)

    override func setUp() {
        super.setUp()
        suiteName = "FavoritesStoreTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    @MainActor func testStartsEmpty() async {
        XCTAssertEqual(store.cats, [])
    }

    @MainActor func testAddIsIdempotent() async {
        store.add(milo)
        store.add(milo)
        XCTAssertEqual(store.cats.map(\.id), ["milo"])
    }

    @MainActor func testKeepsInsertionOrder() async {
        store.add(luna)
        store.add(milo)
        store.add(leo)
        XCTAssertEqual(store.cats.map(\.id), ["luna", "milo", "leo"])
    }

    @MainActor func testRemoveThenReaddAppends() async {
        store.add(milo)
        store.add(luna)
        store.remove(id: "milo")
        store.add(milo)
        XCTAssertEqual(store.cats.map(\.id), ["luna", "milo"])
    }

    @MainActor func testPersistsAcrossInstances() async {
        store.add(milo)
        store.add(luna)
        store.remove(id: "luna")
        let reloaded = FavoritesStore(defaults: defaults)
        XCTAssertEqual(reloaded.cats, [milo])
    }

    @MainActor func testResetClearsPersisted() async {
        store.add(milo)
        store.reset()
        XCTAssertEqual(store.cats, [])
        XCTAssertEqual(FavoritesStore(defaults: defaults).cats, [])
    }

    @MainActor func testContains() async {
        store.add(milo)
        XCTAssertTrue(store.contains(id: "milo"))
        XCTAssertFalse(store.contains(id: "luna"))
    }

    @MainActor func testObserverCalledOnChange() async {
        var calls = 0
        store.observe { calls += 1 }
        store.add(milo)
        XCTAssertEqual(calls, 1)
        store.add(milo)
        XCTAssertEqual(calls, 1, "idempotent re-add must not notify")
        store.remove(id: "milo")
        XCTAssertEqual(calls, 2)
        store.reset()
        XCTAssertEqual(calls, 3)
    }

    @MainActor func testCorruptDataLoadsEmpty() async {
        defaults.set(Data("nope".utf8), forKey: "favorites.v1")
        XCTAssertEqual(FavoritesStore(defaults: defaults).cats, [])
    }
}

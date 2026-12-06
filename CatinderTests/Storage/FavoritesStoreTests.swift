import XCTest
@testable import Catinder

@MainActor
final class FavoritesStoreTests: XCTestCase {
    private let milo = Cat(id: "milo", breedID: "tabby", breedName: "Tabby", imageName: "cat.fill")
    private let luna = Cat(id: "luna", breedID: "siamese", breedName: "Siamese", imageName: "cat.fill")
    private let leo = Cat(id: "leo", breedID: "tabby", breedName: "Tabby", imageName: "cat.fill")

    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: FavoritesStore!

    override func setUp() async throws {
        suiteName = "FavoritesStoreTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        store = FavoritesStore(defaults: defaults)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testStartsEmpty() {
        XCTAssertEqual(store.cats, [])
    }

    func testAddIsIdempotent() {
        store.add(milo)
        store.add(milo)
        XCTAssertEqual(store.cats.map(\.id), ["milo"])
    }

    func testKeepsInsertionOrder() {
        store.add(luna)
        store.add(milo)
        store.add(leo)
        XCTAssertEqual(store.cats.map(\.id), ["luna", "milo", "leo"])
    }

    func testRemoveThenReaddAppends() {
        store.add(milo)
        store.add(luna)
        store.remove(id: "milo")
        store.add(milo)
        XCTAssertEqual(store.cats.map(\.id), ["luna", "milo"])
    }

    func testPersistsAcrossInstances() {
        store.add(milo)
        store.add(luna)
        store.remove(id: "luna")
        let reloaded = FavoritesStore(defaults: defaults)
        XCTAssertEqual(reloaded.cats, [milo])
    }

    func testResetClearsPersisted() {
        store.add(milo)
        store.reset()
        XCTAssertEqual(store.cats, [])
        XCTAssertEqual(FavoritesStore(defaults: defaults).cats, [])
    }

    func testContains() {
        store.add(milo)
        XCTAssertTrue(store.contains(id: "milo"))
        XCTAssertFalse(store.contains(id: "luna"))
    }

    func testObserverCalledOnChange() {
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

    func testCorruptDataLoadsEmpty() {
        defaults.set(Data("nope".utf8), forKey: "favorites.v1")
        XCTAssertEqual(FavoritesStore(defaults: defaults).cats, [])
    }
}

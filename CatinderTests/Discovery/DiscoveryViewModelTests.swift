import XCTest
@testable import Catinder

final class DiscoveryViewModelTests: XCTestCase {
    private let milo = Cat(id: "milo", breedID: "tabby", breedName: "Tabby", imageName: "cat.fill")
    private let luna = Cat(id: "luna", breedID: "siamese", breedName: "Siamese", imageName: "cat.fill")
    private let leo = Cat(id: "leo", breedID: "tabby", breedName: "Tabby", imageName: "cat.fill")

    private var suiteName: String!
    private var defaults: UserDefaults!
    @MainActor private lazy var favorites = FavoritesStore(defaults: defaults)
    @MainActor private lazy var filterStore = BreedFilterStore(defaults: defaults)
    @MainActor private lazy var service = StubCatService()

    override func setUp() {
        super.setUp()
        suiteName = "DiscoveryViewModelTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    @MainActor private func makeViewModel() -> DiscoveryViewModel {
        DiscoveryViewModel(service: service, favorites: favorites, filterStore: filterStore)
    }

    @MainActor private func waitForRequests(_ count: Int) async {
        for _ in 0..<1_000 where service.requestedBreeds.count < count {
            await Task.yield()
        }
        XCTAssertEqual(service.requestedBreeds.count, count)
    }

    @MainActor func testStartsIdle() async {
        XCTAssertEqual(makeViewModel().state, .idle)
    }

    @MainActor func testStartLoadsFirstCat() async {
        service.results = [.success(milo)]
        let vm = makeViewModel()
        await vm.start()
        XCTAssertEqual(vm.state, .loaded(milo))
        XCTAssertEqual(service.requestedBreeds, [nil])
        XCTAssertTrue(vm.canRequest)
        XCTAssertTrue(vm.canFavorite)
    }

    @MainActor func testStartShowsLoadingFirst() async {
        service.results = [.success(milo)]
        service.holdsRequests = true
        let vm = makeViewModel()
        var observed: [DiscoveryViewModel.State] = []
        vm.onChange = { observed.append(vm.state) }
        let task = Task { await vm.start() }
        await waitForRequests(1)
        XCTAssertEqual(vm.state, .loading)
        XCTAssertFalse(vm.canRequest)
        XCTAssertFalse(vm.canFavorite)
        service.release()
        await task.value
        XCTAssertEqual(observed, [.loading, .loaded(milo)])
    }

    @MainActor func testStartOnlyRunsOnce() async {
        service.results = [.success(milo), .success(luna)]
        let vm = makeViewModel()
        await vm.start()
        await vm.start()
        XCTAssertEqual(service.requestedBreeds.count, 1)
        XCTAssertEqual(vm.state, .loaded(milo))
    }

    @MainActor func testFailureThenRetry() async {
        service.results = [.failure(FixtureFailure.unavailable), .success(milo)]
        let vm = makeViewModel()
        await vm.start()
        XCTAssertEqual(vm.state, .failed)
        XCTAssertTrue(vm.canRequest)
        XCTAssertFalse(vm.canFavorite)
        await vm.retry()
        XCTAssertEqual(vm.state, .loaded(milo))
        XCTAssertEqual(service.requestedBreeds.count, 2)
    }

    @MainActor func testNextReplacesCat() async {
        service.results = [.success(milo), .success(luna)]
        let vm = makeViewModel()
        await vm.start()
        await vm.next()
        XCTAssertEqual(vm.state, .loaded(luna))
    }

    @MainActor func testNextFailureLeavesErrorState() async {
        service.results = [.success(milo), .failure(FixtureFailure.unavailable)]
        let vm = makeViewModel()
        await vm.start()
        await vm.next()
        XCTAssertEqual(vm.state, .failed)
    }

    @MainActor func testRequestsIgnoredWhileLoading() async {
        service.results = [.success(milo), .success(luna)]
        service.holdsRequests = true
        let vm = makeViewModel()
        let task = Task { await vm.start() }
        await waitForRequests(1)
        await vm.next()
        await vm.retry()
        service.release()
        await task.value
        XCTAssertEqual(service.requestedBreeds, [nil])
        XCTAssertEqual(vm.state, .loaded(milo))
    }

    @MainActor func testSelectDuringLoadingPersistsAndReloadsAfterward() async {
        service.results = [.success(milo), .success(luna)]
        service.holdsRequests = true
        let vm = makeViewModel()
        var notified = 0
        vm.onChange = { notified += 1 }
        let task = Task { await vm.start() }
        await waitForRequests(1)
        let before = notified

        await vm.select(.tabby)
        await vm.select(.siamese)
        XCTAssertEqual(filterStore.current, .siamese, "the choice persists at once")
        XCTAssertEqual(vm.filter, .siamese)
        XCTAssertGreaterThan(notified, before, "the view hears about the new selection")
        XCTAssertEqual(service.requestedBreeds, [nil], "no second request while one is in flight")

        service.release()
        await waitForRequests(2)
        XCTAssertEqual(vm.state, .loading, "the stale result is discarded, not shown")
        service.release()
        await task.value
        XCTAssertEqual(service.requestedBreeds, [nil, "siamese"])
        XCTAssertEqual(vm.state, .loaded(luna))
    }

    @MainActor func testSelectPersistsAndUsesFilter() async {
        service.results = [.success(milo), .success(milo), .success(leo), .failure(FixtureFailure.unavailable), .success(milo)]
        let vm = makeViewModel()
        await vm.start()
        await vm.select(.tabby)
        XCTAssertEqual(filterStore.current, .tabby)
        XCTAssertEqual(vm.filter, .tabby)
        await vm.next()
        await vm.next()
        XCTAssertEqual(vm.state, .failed)
        await vm.retry()
        XCTAssertEqual(service.requestedBreeds, [nil, "tabby", "tabby", "tabby", "tabby"])
        XCTAssertEqual(vm.state, .loaded(milo))
    }

    @MainActor func testSelectSameFilterRequestsAgain() async {
        service.results = [.success(milo), .success(luna), .success(leo)]
        let vm = makeViewModel()
        await vm.start()
        await vm.select(.all)
        await vm.select(.all)
        XCTAssertEqual(service.requestedBreeds, [nil, nil, nil])
        XCTAssertEqual(vm.state, .loaded(leo))
    }

    @MainActor func testStartUsesPersistedFilter() async {
        filterStore.current = .siamese
        service.results = [.success(luna)]
        let vm = makeViewModel()
        XCTAssertEqual(vm.filter, .siamese)
        await vm.start()
        XCTAssertEqual(service.requestedBreeds, ["siamese"])
    }

    @MainActor func testFavoriteCurrent() async {
        service.results = [.success(milo)]
        let vm = makeViewModel()
        await vm.start()
        vm.favoriteCurrent()
        vm.favoriteCurrent()
        XCTAssertEqual(favorites.cats, [milo])
    }

    @MainActor func testFavoriteIgnoredWhenFailed() async {
        service.results = [.failure(FixtureFailure.unavailable)]
        let vm = makeViewModel()
        await vm.start()
        vm.favoriteCurrent()
        XCTAssertEqual(favorites.cats, [])
    }

    @MainActor func testFilterChangeKeepsFavorites() async {
        service.results = [.success(milo), .success(luna)]
        let vm = makeViewModel()
        await vm.start()
        vm.favoriteCurrent()
        await vm.select(.siamese)
        XCTAssertEqual(favorites.cats, [milo])
        XCTAssertEqual(vm.state, .loaded(luna))
    }

    @MainActor func testIsCurrentFavoriteFollowsStore() async {
        service.results = [.success(milo), .success(luna)]
        let vm = makeViewModel()
        XCTAssertFalse(vm.isCurrentFavorite, "nothing displayed yet")
        await vm.start()
        XCTAssertFalse(vm.isCurrentFavorite)
        vm.favoriteCurrent()
        XCTAssertTrue(vm.isCurrentFavorite)
        await vm.next()
        XCTAssertFalse(vm.isCurrentFavorite, "luna is not saved")
        favorites.add(luna)
        XCTAssertTrue(vm.isCurrentFavorite)
        favorites.remove(id: "luna")
        XCTAssertFalse(vm.isCurrentFavorite)
    }

    @MainActor func testFavoritesChangeNotifiesView() async {
        service.results = [.success(milo)]
        let vm = makeViewModel()
        await vm.start()
        var calls = 0
        vm.onChange = { calls += 1 }
        vm.favoriteCurrent()
        XCTAssertEqual(calls, 1)
        favorites.remove(id: "milo")
        XCTAssertEqual(calls, 2)
    }
}

import Foundation

@MainActor
final class DiscoveryViewModel {
    enum State: Equatable {
        case idle
        case loading
        case loaded(Cat)
        case failed
    }

    private(set) var state: State = .idle
    private var needsReload = false
    var onChange: (() -> Void)?

    private let service: CatService
    private let favorites: FavoritesStore
    private let filterStore: BreedFilterStore

    init(service: CatService, favorites: FavoritesStore, filterStore: BreedFilterStore) {
        self.service = service
        self.favorites = favorites
        self.filterStore = filterStore
        favorites.observe { [weak self] in self?.onChange?() }
    }

    var filter: BreedFilter { filterStore.current }

    var isCurrentFavorite: Bool {
        guard case .loaded(let cat) = state else { return false }
        return favorites.contains(id: cat.id)
    }

    var canRequest: Bool { state != .loading }

    var canFavorite: Bool {
        if case .loaded = state { return true }
        return false
    }

    func start() async {
        guard state == .idle else { return }
        await request()
    }

    func next() async {
        guard canRequest else { return }
        await request()
    }

    func retry() async {
        guard canRequest else { return }
        await request()
    }

    func select(_ filter: BreedFilter) async {
        filterStore.current = filter
        guard canRequest else {
            needsReload = true
            onChange?()
            return
        }
        await request()
    }

    func favoriteCurrent() {
        guard case .loaded(let cat) = state else { return }
        favorites.add(cat)
    }

    private func request() async {
        state = .loading
        onChange?()
        var result: State
        repeat {
            needsReload = false
            do {
                result = .loaded(try await service.nextCat(breedID: filter.breedID))
            } catch {
                result = .failed
            }
        } while needsReload
        state = result
        onChange?()
    }
}

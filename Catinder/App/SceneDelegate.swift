import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let configuration = AppConfiguration()
        let favorites = FavoritesStore()
        let filterStore = BreedFilterStore()
        if configuration.shouldReset {
            favorites.reset()
            filterStore.reset()
        }

        let viewModel = DiscoveryViewModel(
            service: configuration.makeService(),
            favorites: favorites,
            filterStore: filterStore
        )

        let discovery = UINavigationController(rootViewController: DiscoveryViewController(viewModel: viewModel))
        discovery.tabBarItem = makeTabItem(title: "Discovery", symbol: "cat", identifier: "nav.discovery")

        let favoritesTab = UINavigationController(rootViewController: FavoritesViewController(store: favorites))
        favoritesTab.tabBarItem = makeTabItem(title: "Favorites", symbol: "heart", identifier: "nav.favorites")

        let tabs = UITabBarController()
        tabs.viewControllers = [discovery, favoritesTab]
        tabs.selectedIndex = 0

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = tabs
        window.makeKeyAndVisible()
        self.window = window
    }

    private func makeTabItem(title: String, symbol: String, identifier: String) -> UITabBarItem {
        let item = UITabBarItem(title: title, image: UIImage(systemName: symbol), selectedImage: nil)
        item.accessibilityIdentifier = identifier
        return item
    }
}

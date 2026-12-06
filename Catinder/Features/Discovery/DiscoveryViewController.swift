import UIKit

final class DiscoveryViewController: UIViewController {
    private let viewModel: DiscoveryViewModel

    private let loadingIndicator = UIActivityIndicatorView(style: .large)
    private let imageView = UIImageView()
    private let nameLabel = UILabel()
    private let breedLabel = UILabel()
    private let errorLabel = UILabel()
    private let retryButton = UIButton(configuration: .filled())
    private let favoriteButton = UIButton(configuration: .tinted())
    private let nextButton = UIButton(configuration: .filled())
    private let selectionLabel = UILabel()
    private let filterButtons: [(filter: BreedFilter, button: UIButton)] = BreedFilter.allCases.map { ($0, UIButton()) }

    init(viewModel: DiscoveryViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        title = "Discovery"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        configureViews()
        layoutViews()
        viewModel.onChange = { [weak self] in self?.render() }
        render()
        Task { await viewModel.start() }
    }

    private func configureViews() {
        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.accessibilityIdentifier = "cat.loading"

        imageView.contentMode = .scaleAspectFit
        imageView.tintColor = .systemOrange
        imageView.isAccessibilityElement = true
        imageView.accessibilityTraits = .image
        imageView.accessibilityLabel = "Cat photo"
        imageView.accessibilityIdentifier = "cat.image"

        nameLabel.font = .preferredFont(forTextStyle: .largeTitle)
        nameLabel.textAlignment = .center
        nameLabel.accessibilityIdentifier = "cat.name"

        breedLabel.font = .preferredFont(forTextStyle: .title3)
        breedLabel.textColor = .secondaryLabel
        breedLabel.textAlignment = .center

        errorLabel.text = "Couldn't load a cat."
        errorLabel.textColor = .systemRed
        errorLabel.textAlignment = .center
        errorLabel.numberOfLines = 0
        errorLabel.accessibilityIdentifier = "cat.error"

        configure(retryButton, title: "Retry", symbol: "arrow.clockwise", identifier: "cat.retry") { vm in
            await vm.retry()
        }
        configure(nextButton, title: "Next", symbol: "arrow.right", identifier: "cat.next") { vm in
            await vm.next()
        }
        favoriteButton.configuration?.imagePadding = 6
        favoriteButton.accessibilityIdentifier = "cat.favorite"
        favoriteButton.addAction(UIAction { [weak self] _ in self?.viewModel.favoriteCurrent() }, for: .primaryActionTriggered)

        selectionLabel.font = .preferredFont(forTextStyle: .footnote)
        selectionLabel.textColor = .secondaryLabel
        selectionLabel.textAlignment = .center
        selectionLabel.accessibilityIdentifier = "breed.selection"

        for (filter, button) in filterButtons {
            button.accessibilityIdentifier = "breed.\(filter.rawValue)"
            button.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                Task { await self.viewModel.select(filter) }
            }, for: .primaryActionTriggered)
        }
    }

    private static func title(for filter: BreedFilter) -> String {
        switch filter {
        case .all: "All"
        case .tabby: "Tabby"
        case .siamese: "Siamese"
        }
    }

    private func configure(
        _ button: UIButton,
        title: String,
        symbol: String,
        identifier: String,
        action: @escaping @MainActor (DiscoveryViewModel) async -> Void
    ) {
        button.configuration?.title = title
        button.configuration?.image = UIImage(systemName: symbol)
        button.configuration?.imagePadding = 6
        button.accessibilityIdentifier = identifier
        button.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            Task { await action(self.viewModel) }
        }, for: .primaryActionTriggered)
    }

    private func layoutViews() {
        let actions = UIStackView(arrangedSubviews: [favoriteButton, nextButton])
        actions.axis = .horizontal
        actions.spacing = 16

        let stack = UIStackView(arrangedSubviews: [
            loadingIndicator, imageView, nameLabel, breedLabel, errorLabel, retryButton, actions
        ])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.setCustomSpacing(4, after: nameLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        let filterRow = UIStackView(arrangedSubviews: filterButtons.map(\.button))
        filterRow.axis = .horizontal
        filterRow.spacing = 8
        filterRow.distribution = .fillEqually
        let filterSection = UIStackView(arrangedSubviews: [filterRow, selectionLabel])
        filterSection.axis = .vertical
        filterSection.spacing = 6
        filterSection.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(filterSection)

        NSLayoutConstraint.activate([
            filterSection.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            filterSection.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            filterSection.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stack.topAnchor.constraint(greaterThanOrEqualTo: filterSection.bottomAnchor, constant: 16),
            stack.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor).withPriority(.defaultHigh),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.layoutMarginsGuide.trailingAnchor),
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 180),
            imageView.heightAnchor.constraint(equalToConstant: 180)
        ])
    }

    private func render() {
        let state = viewModel.state
        let isLoading = state == .idle || state == .loading
        let isFailed = state == .failed
        var cat: Cat?
        if case .loaded(let loaded) = state { cat = loaded }

        if isLoading {
            loadingIndicator.startAnimating()
        } else {
            loadingIndicator.stopAnimating()
        }

        imageView.isHidden = cat == nil
        imageView.image = cat.flatMap { UIImage(systemName: $0.imageName) }
        nameLabel.isHidden = cat == nil
        nameLabel.text = cat?.id.capitalized
        nameLabel.accessibilityValue = cat?.id
        breedLabel.isHidden = cat == nil
        breedLabel.text = cat?.breedName

        errorLabel.isHidden = !isFailed
        retryButton.isHidden = !isFailed
        retryButton.isEnabled = viewModel.canRequest

        favoriteButton.isHidden = cat == nil
        favoriteButton.isEnabled = viewModel.canFavorite
        let isSaved = viewModel.isCurrentFavorite
        favoriteButton.configuration?.title = isSaved ? "Saved" : "Favorite"
        favoriteButton.configuration?.image = UIImage(systemName: isSaved ? "heart.fill" : "heart")
        nextButton.isHidden = isLoading
        nextButton.isEnabled = viewModel.canRequest

        let selected = viewModel.filter
        selectionLabel.text = "Filter: \(Self.title(for: selected))"
        selectionLabel.accessibilityValue = selected.rawValue
        for (filter, button) in filterButtons {
            var configuration: UIButton.Configuration = filter == selected ? .filled() : .tinted()
            configuration.title = Self.title(for: filter)
            button.configuration = configuration
            button.isSelected = filter == selected
        }
    }
}

private extension NSLayoutConstraint {
    func withPriority(_ priority: UILayoutPriority) -> NSLayoutConstraint {
        self.priority = priority
        return self
    }
}

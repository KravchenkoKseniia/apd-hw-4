import UIKit

final class FavoriteCell: UITableViewCell {
    static let reuseIdentifier = "FavoriteCell"

    private let photoView = UIImageView()
    private let nameLabel = UILabel()
    private let removeButton = UIButton(configuration: .gray())
    private var onRemove: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        isAccessibilityElement = false

        photoView.contentMode = .scaleAspectFit
        photoView.tintColor = .systemOrange

        nameLabel.font = .preferredFont(forTextStyle: .body)
        nameLabel.adjustsFontForContentSizeCategory = true

        removeButton.configuration?.title = "Remove"
        removeButton.configuration?.baseForegroundColor = .systemRed
        removeButton.addAction(UIAction { [weak self] _ in self?.onRemove?() }, for: .primaryActionTriggered)
        removeButton.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [photoView, nameLabel, removeButton])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            row.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            photoView.widthAnchor.constraint(equalToConstant: 44),
            photoView.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func configure(with cat: Cat, onRemove: @escaping () -> Void) {
        self.onRemove = onRemove
        photoView.image = UIImage(systemName: cat.imageName)
        nameLabel.text = "\(cat.id.capitalized) · \(cat.breedName)"
        nameLabel.accessibilityIdentifier = "favorite.\(cat.id)"
        nameLabel.accessibilityValue = cat.id
        removeButton.accessibilityIdentifier = "favorite.remove.\(cat.id)"
        removeButton.accessibilityLabel = "Remove \(cat.id.capitalized)"
    }
}

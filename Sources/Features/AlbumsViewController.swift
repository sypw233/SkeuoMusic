import UIKit

/// 专辑页：两列封面网格，封面下方是专辑名与艺人名；点进去是该专辑的歌曲列表。
@MainActor
final class AlbumsViewController: SkeuoListPageViewController {

    private let store: LibraryStore
    private let engine: PlayerEngine

    private var albums: [(name: String, artist: String, tracks: [Track])] = []
    private var collectionView: UICollectionView?
    private var artworkTasks: [IndexPath: Task<Void, Never>] = [:]

    init(store: LibraryStore, engine: PlayerEngine) {
        self.store = store
        self.engine = engine
        super.init(title: "专辑", actionTitle: "封面流")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        for task in artworkTasks.values {
            task.cancel()
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = SkeuoTheme.Metrics.gridSpacing
        layout.minimumLineSpacing = SkeuoTheme.Metrics.gridSpacing
        layout.sectionInset = UIEdgeInsets(
            top: SkeuoTheme.Metrics.gridSpacing,
            left: SkeuoTheme.Metrics.gridSpacing,
            bottom: SkeuoTheme.Metrics.gridSpacing,
            right: SkeuoTheme.Metrics.gridSpacing
        )

        let collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collection.translatesAutoresizingMaskIntoConstraints = false
        collection.backgroundColor = SkeuoTheme.Color.tableBackground
        collection.dataSource = self
        collection.delegate = self
        collection.register(AlbumGridCell.self, forCellWithReuseIdentifier: AlbumGridCell.reuseID)
        collection.alwaysBounceVertical = true
        contentView.addSubview(collection)
        collectionView = collection

        // 右上角「封面流」：进 Cover Flow，转着挑专辑。
        navBar.onAction = { [weak self] in
            guard let self, !self.albums.isEmpty else { return }
            self.pushOrPresent(CoverFlowViewController(albums: self.albums, engine: self.engine))
        }

        NSLayoutConstraint.activate([
            collection.topAnchor.constraint(equalTo: contentView.topAnchor),
            collection.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            collection.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            collection.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])

        onSearch = { [weak self] text in
            self?.applyQuery(text)
        }

        Task { await reload() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        applyQuery("")
    }

    // MARK: - 数据

    private func reload() async {
        await store.reload()
        applyQuery("")
    }

    private func applyQuery(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        albums = store.albums().filter { album in
            trimmed.isEmpty
                || album.name.localizedStandardContains(trimmed)
                || album.artist.localizedStandardContains(trimmed)
        }
        collectionView?.reloadData()

        if store.tracks.isEmpty {
            setStatus("还没有音乐。")
        } else if albums.isEmpty {
            setStatus("没有匹配的专辑。")
        } else {
            setStatus(nil)
        }
    }
}

extension AlbumsViewController: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        albums.count
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: AlbumGridCell.reuseID,
            for: indexPath
        ) as! AlbumGridCell

        let album = albums[indexPath.item]
        cell.configure(name: album.name, artist: album.artist)
        cell.setArtwork(ArtworkProvider.shared.placeholder(size: CGSize(width: 300, height: 300)))

        artworkTasks[indexPath]?.cancel()
        guard let track = album.tracks.first else { return cell }
        artworkTasks[indexPath] = Task { @MainActor [weak cell] in
            let image = await ArtworkProvider.shared.artwork(for: track)
            guard !Task.isCancelled else { return }
            cell?.setArtwork(image)
        }
        return cell
    }

    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> CGSize {
        let spacing = SkeuoTheme.Metrics.gridSpacing
        let side = floor((collectionView.bounds.width - spacing * 3) / 2)
        return CGSize(width: side, height: side + SkeuoTheme.Metrics.gridLabelHeight)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let album = albums[indexPath.item]
        presentDetail(
            SongListViewController(title: album.name, tracks: album.tracks, engine: engine)
        )
    }
}

/// 专辑网格单元格：正方形封面（无圆角）+ 下方两行文字。
private final class AlbumGridCell: UICollectionViewCell {

    static let reuseID = "AlbumGridCell"

    private let artworkView = UIImageView()
    private let nameLabel = UILabel()
    private let artistLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)

        artworkView.contentMode = .scaleAspectFill
        artworkView.clipsToBounds = true
        artworkView.layer.borderWidth = 1
        artworkView.layer.borderColor = UIColor.black.withAlphaComponent(0.25).cgColor
        artworkView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(artworkView)

        nameLabel.font = SkeuoTheme.Font.gridTitle()
        nameLabel.textColor = SkeuoTheme.Color.textPrimary
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(nameLabel)

        artistLabel.font = SkeuoTheme.Font.gridDetail()
        artistLabel.textColor = SkeuoTheme.Color.textSecondary
        artistLabel.lineBreakMode = .byTruncatingTail
        artistLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(artistLabel)

        NSLayoutConstraint.activate([
            artworkView.topAnchor.constraint(equalTo: contentView.topAnchor),
            artworkView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            artworkView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            artworkView.heightAnchor.constraint(equalTo: artworkView.widthAnchor),

            nameLabel.topAnchor.constraint(equalTo: artworkView.bottomAnchor, constant: 4),
            nameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            nameLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),

            artistLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor),
            artistLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            artistLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        artworkView.image = nil
    }

    func configure(name: String, artist: String) {
        nameLabel.text = name
        artistLabel.text = artist
        accessibilityLabel = "\(name)，\(artist)"
    }

    func setArtwork(_ image: UIImage?) {
        artworkView.image = image
    }
}

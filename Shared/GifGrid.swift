import SwiftUI
import UIKit

/// 내 보관함과 KLIPY 를 다른 구역에 두는 목록. 보이는 칸만 만들어 움짤이 많아도 메모리가 늘지 않는다.
struct GifGrid: UIViewRepresentable {
    @ObservedObject var model: Browse
    var cellHeight: CGFloat = 78

    func makeCoordinator() -> Coordinator { Coordinator(model) }

    func makeUIView(context: Context) -> UICollectionView {
        let v = UICollectionView(frame: .zero, collectionViewLayout: Self.layout(cellHeight))
        v.backgroundColor = .clear
        v.delegate = context.coordinator
        v.alwaysBounceVertical = true
        v.delaysContentTouches = false
        context.coordinator.attach(v)
        return v
    }

    func updateUIView(_ v: UICollectionView, context: Context) { context.coordinator.update() }

    /// 한 줄에 세 칸. `repeatingSubitem` 은 칸 너비를 나눠 주지 않는다. 줄 전체 너비로 적으면 첫 칸만 보이고 둘째, 셋째는 화면 밖으로 밀려 누를 수 없다.
    private static func layout(_ height: CGFloat) -> UICollectionViewLayout {
        let columns = 3, gap: CGFloat = 7, side: CGFloat = 3
        return UICollectionViewCompositionalLayout { _, around in
            let room = around.container.effectiveContentSize.width - side * 2 - gap * CGFloat(columns - 1)
            let scale = max(around.traitCollection.displayScale, 1)
            let width = max((room / CGFloat(columns) * scale).rounded(.down) / scale, 1)
            let item = NSCollectionLayoutItem(layoutSize: .init(widthDimension: .absolute(width), heightDimension: .fractionalHeight(1)))
            let group = NSCollectionLayoutGroup.horizontal(
                layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(height)),
                repeatingSubitem: item, count: columns)
            group.interItemSpacing = .fixed(gap)
            let s = NSCollectionLayoutSection(group: group)
            s.interGroupSpacing = gap
            s.contentInsets = .init(top: 2, leading: side, bottom: 8, trailing: side)
            s.boundarySupplementaryItems = [.init(
                layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .estimated(22)),
                elementKind: UICollectionView.elementKindSectionHeader, alignment: .top)]
            return s
        }
    }

    @MainActor
    final class Coordinator: NSObject, UICollectionViewDelegate {
        enum Part: Int { case mine, klipy }
        private let model: Browse
        private var source: UICollectionViewDiffableDataSource<Part, String>!
        private var byID: [String: Shown] = [:]
        private weak var view: UICollectionView?

        init(_ model: Browse) { self.model = model }

        func attach(_ v: UICollectionView) {
            view = v
            let cell = UICollectionView.CellRegistration<GifCell, String> { [weak self] c, _, id in
                guard let self, let g = self.byID[id] else { return }
                c.show(g, self.model.marks[id], done: self.model.doneText)
            }
            source = UICollectionViewDiffableDataSource<Part, String>(collectionView: v) { v, at, id in v.dequeueConfiguredReusableCell(using: cell, for: at, item: id) }
            let head = UICollectionView.SupplementaryRegistration<Header>(elementKind: UICollectionView.elementKindSectionHeader) { [weak self] h, _, at in
                guard let self, let part = self.source.sectionIdentifier(for: at.section) else { return }
                self.fill(h, part)
            }
            source.supplementaryViewProvider = { v, _, at in v.dequeueConfiguredReusableSupplementary(using: head, for: at) }
            update()
        }

        private func fill(_ h: Header, _ part: Part) {
            switch part {
            case .mine: h.show("내 보관함", nil, model.mineNote)
            case .klipy: h.show("KLIPY 검색 결과", "Powered by KLIPY", model.remoteNote)
            }
        }

        func update() {
            let remote = model.remoteShown
            byID = Dictionary((model.mine + remote).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            var s = NSDiffableDataSourceSnapshot<Part, String>()
            s.appendSections([.mine])
            s.appendItems(model.mine.map(\.id), toSection: .mine)
            if model.remote != .off {
                s.appendSections([.klipy])
                s.appendItems(remote.map(\.id), toSection: .klipy)
            }
            source.apply(s, animatingDifferences: false)
            guard let view else { return }
            for at in view.indexPathsForVisibleItems {
                if let id = source.itemIdentifier(for: at), let g = byID[id], let c = view.cellForItem(at: at) as? GifCell {
                    c.show(g, model.marks[id], done: model.doneText)
                }
            }
            for at in view.indexPathsForVisibleSupplementaryElements(ofKind: UICollectionView.elementKindSectionHeader) {
                if let h = view.supplementaryView(forElementKind: UICollectionView.elementKindSectionHeader, at: at) as? Header,
                   let part = source.sectionIdentifier(for: at.section) { fill(h, part) }
            }
            view.collectionViewLayout.invalidateLayout()
        }

        func collectionView(_ v: UICollectionView, didSelectItemAt at: IndexPath) {
            v.deselectItem(at: at, animated: false)
            if let id = source.itemIdentifier(for: at), let g = byID[id] { model.pick(g) }
        }
    }
}

final class GifCell: UICollectionViewCell {
    private let player = GifPlayerView()
    private let badge = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 9
        contentView.clipsToBounds = true
        contentView.backgroundColor = UIColor(Theme.soft)
        player.contentMode = .scaleAspectFill
        player.clipsToBounds = true
        badge.font = .systemFont(ofSize: 12, weight: .bold)
        badge.textColor = .white
        badge.textAlignment = .center
        badge.backgroundColor = UIColor(Theme.blue)
        contentView.layer.borderColor = UIColor(Theme.blue).cgColor
        contentView.addSubview(player)
        contentView.addSubview(badge)
        isAccessibilityElement = true
        accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        player.frame = contentView.bounds
        badge.frame = CGRect(x: 0, y: contentView.bounds.height - 20, width: contentView.bounds.width, height: 20)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        player.play(nil)
    }

    func show(_ g: Shown, _ mark: Browse.Mark?, done: String) {
        player.play(g.preview)
        badge.isHidden = mark == nil
        badge.text = mark == .done ? done : "받는 중"
        contentView.layer.borderWidth = mark == nil ? 0 : 3
        accessibilityLabel = g.label
        accessibilityValue = mark == .done ? done : nil
        accessibilityIdentifier = g.mine ? "mine" : "klipy"
    }
}

private final class Header: UICollectionReusableView {
    private let title = UILabel(), right = UILabel(), note = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        title.font = .systemFont(ofSize: 12, weight: .semibold)
        right.font = .systemFont(ofSize: 12)
        note.font = .systemFont(ofSize: 14)
        note.numberOfLines = 0
        for l in [title, right, note] { l.textColor = UIColor(Theme.sub) }
        right.textAlignment = .right
        let top = UIStackView(arrangedSubviews: [title, right])
        let all = UIStackView(arrangedSubviews: [top, note])
        all.axis = .vertical
        all.spacing = 6
        all.translatesAutoresizingMaskIntoConstraints = false
        addSubview(all)
        let bottom = all.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -5)
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            all.topAnchor.constraint(equalTo: topAnchor, constant: 3), bottom,
            all.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 3),
            all.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -3),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    func show(_ t: String, _ r: String?, _ n: String?) {
        title.text = t
        right.text = r
        note.text = n
        note.isHidden = n == nil
    }
}

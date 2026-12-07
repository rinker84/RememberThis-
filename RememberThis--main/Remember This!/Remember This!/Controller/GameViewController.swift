//
//  GameViewController.swift
//  Remember This!
//
//  Created by Rolan on 11/16/26.
//

import UIKit

/// The game screen.
class GameViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {

    var category: String = ""
    var gridSize: Int = 6
    private var cards: [Card] = []
    private var items: [CardItem] = []
    /// First card flipped this turn.
    private var firstSelectedIndex: Int?
    /// Blocks taps while a wrong pair is showing.
    private var isEvaluatingPair = false
    private var moves = 0
    
    private var pendingFlipBack: DispatchWorkItem?

  
    /// Offline image name prefixes.
    private let categoryPrefixes: [String: String] = [
        "TV/Movies": "tvmovies",
        "Video Games": "videogames",
        "Sports": "sports",
        "Anime": "anime",
        "Food": "food"
    ]
    private let itemsPerCategory = 32

    private let imageService = CardImageService.shared
    private let loadingIndicator = UIActivityIndicatorView(style: .large)
    private var loadTask: Task<Void, Never>?

    @IBOutlet weak var collectionView: UICollectionView!

    /// Sets up the screen and starts loading.
    override func viewDidLoad() {
        super.viewDidLoad()

        title = "\(category) (\(gridSize)x\(gridSize))"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .refresh,
            target: self,
            action: #selector(restartTapped)
        )

        collectionView.dataSource = self
        collectionView.delegate = self

        setupLoadingIndicator()
        loadItemsAndStart()
    }

    /// Cancels loading when leaving.
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isMovingFromParent {
            loadTask?.cancel()
        }
    }

    // MARK: - Loading cards from the internet
    // Note: written with help from Claude (Anthropic's AI assistant).

    /// Downloads cards, then deals the board.
    private func loadItemsAndStart() {
        showLoading(true)

        loadTask = Task { [weak self] in
            guard let self else { return }

            do {
                let fetched = try await imageService.fetchItems(for: category, count: itemsPerCategory)
                await imageService.preloadImages(for: fetched)
                items = fetched
            } catch {
                if Task.isCancelled { return }
                items = offlineItems(for: category)
                showOfflineNotice()
            }

            if Task.isCancelled { return }
            showLoading(false)
            setupGame(gridSize: gridSize, items: items)
        }
    }

    private func setupLoadingIndicator() {
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        loadingIndicator.hidesWhenStopped = true
        view.addSubview(loadingIndicator)
        NSLayoutConstraint.activate([
            loadingIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    /// Toggles the loading spinner.
    private func showLoading(_ isLoading: Bool) {
        if isLoading {
            loadingIndicator.startAnimating()
        } else {
            loadingIndicator.stopAnimating()
        }
        collectionView.isHidden = isLoading
        navigationItem.rightBarButtonItem?.isEnabled = !isLoading
    }

    /// Alert when pictures can't load.
    private func showOfflineNotice() {
        let alert = UIAlertController(
            title: "Couldn't Load Pictures",
            message: "Check your internet connection. You can still play, but the cards will show names instead of pictures.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    /// Backup cards for offline play.
    private func offlineItems(for category: String) -> [CardItem] {
        let prefix = categoryPrefixes[category]
            ?? category.lowercased().filter { $0.isLetter || $0.isNumber }
        return (1...itemsPerCategory).map { CardItem(name: "\(prefix)_\($0)", imageURL: nil) }
    }

    /// Restart button.
    @objc private func restartTapped() {
        setupGame(gridSize: gridSize, items: items)
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {

        return cards.count

    }
    /// Draws one card.
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {

        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "CardCell", for: indexPath) as! CardCollectionViewCell

        let card = cards[indexPath.item]
        cell.configure(with: card, image: imageService.cachedImage(for: card.imageURL))
        return cell
    }
    /// Card tapped.
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {

        handleCardSelection(at: indexPath.item)
    }
    /// Card size for the grid.
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {

        let spacing: CGFloat = 8
        let totalSpacing = spacing * CGFloat(gridSize - 1)

        let availableWidth = collectionView.bounds.width - totalSpacing
        let cardWidth = floor(availableWidth / CGFloat(gridSize))

        return CGSize(width: cardWidth, height: cardWidth)
    }
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumInteritemSpacingForSectionAt section: Int) -> CGFloat {
    return 8
    }
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumLineSpacingForSectionAt section: Int) -> CGFloat {
    return 8
    }
    /// Shuffles and deals a new game.
    func setupGame(gridSize: Int, items: [CardItem]) {
        let totalCards = gridSize * gridSize
        let neededPairs = totalCards / 2

        var chosenItems: [CardItem] = []
        while chosenItems.count < neededPairs {
            chosenItems.append(contentsOf: items.shuffled())
        }
        let selected = Array(chosenItems.prefix(neededPairs))

        cards = (selected + selected)
            .map { Card(value: $0.name, imageURL: $0.imageURL) }
            .shuffled()

        pendingFlipBack?.cancel()
        pendingFlipBack = nil
        firstSelectedIndex = nil
        isEvaluatingPair = false
        moves = 0
        collectionView.reloadData()
    }
    /// Flips a card and checks for a match.
    func handleCardSelection(at index: Int) {
        guard !isEvaluatingPair,
              cards.indices.contains(index),
              !cards[index].isFaceUp,
              !cards[index].isMatched else {
            return
        }

        cards[index].isFaceUp = true
        collectionView.reloadItems(at: [IndexPath(item: index, section: 0)])

        guard let firstIndex = firstSelectedIndex else {
            firstSelectedIndex = index
            return
        }

        firstSelectedIndex = nil
        moves += 1

        if cards[firstIndex].value == cards[index].value {
            cards[firstIndex].isMatched = true
            cards[index].isMatched = true
            collectionView.reloadItems(at: [
                IndexPath(item: firstIndex, section: 0),
                IndexPath(item: index, section: 0)
            ])
            checkForWin()
        } else {
            isEvaluatingPair = true
            let flipBack = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.cards[firstIndex].isFaceUp = false
                self.cards[index].isFaceUp = false
                self.collectionView.reloadItems(at: [
                    IndexPath(item: firstIndex, section: 0),
                    IndexPath(item: index, section: 0)
                ])
                self.isEvaluatingPair = false
                self.pendingFlipBack = nil
            }
            pendingFlipBack = flipBack
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: flipBack)
        }
    }

    /// Shows the win alert when done.
    private func checkForWin() {
        if !cards.isEmpty && cards.allSatisfy({ $0.isMatched }) {
            let alert = UIAlertController(
                title: "You Win!",
                message: "You matched every pair in \(moves) moves.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Play Again", style: .default) { [weak self] _ in
                guard let self else { return }
                self.setupGame(gridSize: self.gridSize, items: self.items)
            })
            alert.addAction(UIAlertAction(title: "Change Category", style: .cancel) { [weak self] _ in
                self?.navigationController?.popViewController(animated: true)
            })
            present(alert, animated: true)
        }
    }
}

//
//  GameViewController.swift
//  Remember This!
//
//  Created by Rolan on 11/16/26.
//

import UIKit

class GameViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {

    var category: String = ""
    var gridSize: Int = 6
    private var cards: [Card] = []
    private var firstSelectedIndex: Int?
    private var isEvaluatingPair = false
    private var moves = 0
    
    private var pendingFlipBack: DispatchWorkItem?

  
    private let categoryPrefixes: [String: String] = [
        "TV/Movies": "tvmovies",
        "Video Games": "videogames",
        "Sports": "sports",
        "Anime": "anime",
        "Food": "food"
    ]
    /// Enough unique items for the largest (8x8 = 32 pairs) board.
    private let itemsPerCategory = 32

    @IBOutlet weak var collectionView: UICollectionView!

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

        setupGame(gridSize: gridSize, items: itemNames(for: category))
    }

    private func itemNames(for category: String) -> [String] {
        let prefix = categoryPrefixes[category]
            ?? category.lowercased().filter { $0.isLetter || $0.isNumber }
        return (1...itemsPerCategory).map { "\(prefix)_\($0)" }
    }

    @objc private func restartTapped() {
        setupGame(gridSize: gridSize, items: itemNames(for: category))
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {

        return cards.count

    }
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {

        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "CardCell", for: indexPath) as! CardCollectionViewCell

        cell.configure(with: cards[indexPath.item])
        return cell
    }
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {

        handleCardSelection(at: indexPath.item)
    }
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
    func setupGame(gridSize: Int, items: [String]) {
        let totalCards = gridSize * gridSize
        let neededPairs = totalCards / 2

        var chosenItems: [String] = []
        while chosenItems.count < neededPairs {
            chosenItems.append(contentsOf: items.shuffled())
        }
        let selected = Array(chosenItems.prefix(neededPairs))

        cards = (selected + selected)
            .map { Card(value: $0) }
            .shuffled()

        pendingFlipBack?.cancel()
        pendingFlipBack = nil
        firstSelectedIndex = nil
        isEvaluatingPair = false
        moves = 0
        collectionView.reloadData()
    }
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

    private func checkForWin() {
        if !cards.isEmpty && cards.allSatisfy({ $0.isMatched }) {
            let alert = UIAlertController(
                title: "You Win!",
                message: "You matched every pair in \(moves) moves.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Play Again", style: .default) { [weak self] _ in
                guard let self else { return }
                self.setupGame(gridSize: self.gridSize, items: self.itemNames(for: self.category))
            })
            alert.addAction(UIAlertAction(title: "Change Category", style: .cancel) { [weak self] _ in
                self?.navigationController?.popViewController(animated: true)
            })
            present(alert, animated: true)
        }
    }
}

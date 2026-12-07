//
//  CardCollectionViewCell.swift
//  Remember This!
//
//  Created by Rolan on 11/16/26.
//

import UIKit

/// One card on the board.
class CardCollectionViewCell: UICollectionViewCell {
    @IBOutlet weak var cardImageView: UIImageView!

    /// Shows the name if there's no picture.
    private let fallbackLabel = UILabel()

    /// One-time cell setup.
    override func awakeFromNib() {
        super.awakeFromNib()

        layer.cornerRadius = 8
        clipsToBounds = true

        cardImageView.contentMode = .scaleAspectFit

        fallbackLabel.textAlignment = .center
        fallbackLabel.numberOfLines = 0
        fallbackLabel.adjustsFontSizeToFitWidth = true
        fallbackLabel.minimumScaleFactor = 0.4
        fallbackLabel.font = .preferredFont(forTextStyle: .caption1)
        fallbackLabel.textColor = .label
        contentView.addSubview(fallbackLabel)
    }

    /// Sizes the image and label.
    override func layoutSubviews() {
        super.layoutSubviews()
        let inset = contentView.bounds.width * 0.1
        cardImageView.frame = contentView.bounds.insetBy(dx: inset, dy: inset)
        fallbackLabel.frame = contentView.bounds.insetBy(dx: 4, dy: 4)
    }

    /// Draws the card face up or face down.
    func configure(with card: Card, image: UIImage? = nil) {
        if card.isFaceUp || card.isMatched {
            // Front of the card.
            backgroundColor = .secondarySystemBackground
            let picture = image ?? UIImage(named: card.value)
            cardImageView.image = picture
            cardImageView.tintColor = nil
            fallbackLabel.text = picture == nil ? card.value : nil
            contentView.alpha = card.isMatched ? 0.4 : 1.0
        } else {
            // Back of the card.
            backgroundColor = .systemTeal
            cardImageView.image = UIImage(systemName: "questionmark")
            cardImageView.tintColor = .white
            fallbackLabel.text = nil
            contentView.alpha = 1.0
        }
    }
}


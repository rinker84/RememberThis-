//
//  CardCollectionViewCell.swift
//  Remember This!
//
//  Created by Rolan on 11/16/26.
//

import UIKit

class CardCollectionViewCell: UICollectionViewCell {
    @IBOutlet weak var cardImageView: UIImageView!

    /// Shown in place of the image when no asset exists for the card's value yet.
    private let fallbackLabel = UILabel()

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

    override func layoutSubviews() {
        super.layoutSubviews()
        let inset = contentView.bounds.width * 0.1
        cardImageView.frame = contentView.bounds.insetBy(dx: inset, dy: inset)
        fallbackLabel.frame = contentView.bounds.insetBy(dx: 4, dy: 4)
    }

    func configure(with card: Card) {
        if card.isFaceUp || card.isMatched {
            // Front of the card: the asset named after the card's value, or its name as text.
            backgroundColor = .secondarySystemBackground
            let image = UIImage(named: card.value)
            cardImageView.image = image
            cardImageView.tintColor = nil
            fallbackLabel.text = image == nil ? card.value : nil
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


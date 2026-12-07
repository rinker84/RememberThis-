//
//  Card.swift
//  Remember This!
//
//  Created by Rolan on 11/28/26.
//
import Foundation

/// A name and picture for a pair of cards.
struct CardItem {
    let name: String
    let imageURL: URL?
}

/// One card's data.
struct Card: Equatable {
    let id = UUID()
    /// Matching cards share this value.
    let value: String
    let imageURL: URL?
    var isFaceUp = false
    var isMatched = false
}

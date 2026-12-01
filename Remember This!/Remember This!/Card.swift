//
//  Card.swift
//  Remember This!
//
//  Created by Rolan on 11/28/26.
//
import Foundation

struct Card: Equatable {
    let id = UUID()
    let value: String
    var isFaceUp = false
    var isMatched = false
}

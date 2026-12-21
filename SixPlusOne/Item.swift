//
//  Item.swift
//  SixPlusOne
//
//  Created by Guy Powell on 21/12/2026.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}

//
//  LeafNodeWidgetBundle.swift
//  LeafNodeWidget
//
//  Created by Marcos Ashton on 30/01/2026.
//

import WidgetKit
import SwiftUI

@main
struct LeafNodeWidgetBundle: WidgetBundle {
    var body: some Widget {
        LeafNodeWidget()
        LeafNodeWidgetControl()
        LeafNodeWidgetLiveActivity()
    }
}

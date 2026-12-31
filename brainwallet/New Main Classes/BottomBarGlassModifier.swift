//
//  BottomBarGlassModifier.swift
//  brainwallet
//
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//

import SwiftUI

/// The bottom bar's background: Liquid Glass on iOS 26+, a thin material capsule before it.
struct BottomBarGlassModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(.regular, in: .capsule)
        } else {
            content.background(.ultraThinMaterial, in: Capsule())
        }
    }
}

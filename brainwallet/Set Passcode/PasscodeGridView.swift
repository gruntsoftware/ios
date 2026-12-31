//
//  PasscodeGridView.swift
//  brainwallet
//
//  Created by Kerry Washington on 23/04/2025.
//  Copyright © 2025 Grunt Software, LTD. All rights reserved.
//
import SwiftUI
struct PasscodeGridView: View {

    let detailFont: Font = .ibmPlexSansRegular(size: 24.0)
    let elementSpacing = 2.0

    @Binding
    var digits: [Int]

    @Binding
    var userPrefersDarkMode: Bool

    init(digits: Binding<[Int]>, userPrefersDarkMode: Binding<Bool>) {
        _userPrefersDarkMode = userPrefersDarkMode
        _digits = digits
    }

    var body: some View {

        Grid(horizontalSpacing: elementSpacing, verticalSpacing: elementSpacing) {
            GridRow {
                CodeButton(index: 1, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
                CodeButton(index: 2, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
                CodeButton(index: 3, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
            }

            GridRow {
                CodeButton(index: 4, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
                CodeButton(index: 5, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
                CodeButton(index: 6, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
            }

            GridRow {
                CodeButton(index: 7, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
                CodeButton(index: 8, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
                CodeButton(index: 9, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
            }

            GridRow {
                CodeButton(index: -1, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
                CodeButton(index: 0, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
                CodeButton(index: -2, digits: $digits, userPrefersDarkMode: $userPrefersDarkMode)
            }
        }
    }
}

struct CodeButton: View {
    let buttonSize = 60.0
    let detailFont: Font = .ibmPlexSansRegular(size: 28.0)
    var index: Int

    @Binding
    var digits: [Int]

    @Binding
    var userPrefersDarkMode: Bool

    init (index: Int, digits: Binding<[Int]>, userPrefersDarkMode: Binding<Bool>) {
        _digits = digits
        _userPrefersDarkMode = userPrefersDarkMode
        self.index = index
    }

    var body: some View {
        Button {
            let digitCount = digits.count
            if index >= 0 && digitCount < kPinDigitConstant {
                $digits.wrappedValue.append(index)
            } else if index == -2 && digitCount > 0 {
                digits.removeLast()
            }

        } label: {
            ZStack {
                Ellipse()
                .frame(width: buttonSize,
                       height: buttonSize)
                    .foregroundColor(index >= 0 ? BrainwalletColor.background : .clear)

                if index == -2 {
                    Image(systemName: "arrow.backward")
                        .resizable()
                        .foregroundColor(userPrefersDarkMode ? .white : BrainwalletColor.grape)
                        .frame(maxWidth: buttonSize * 0.25,
                               maxHeight: buttonSize * 0.25)
                        .padding()
                } else if index == -1 {
                    EmptyView()
                } else {
                    Text(index.formatted())
                        .modifier(BWIPSLight(size: 18.0))
                        .foregroundColor(userPrefersDarkMode ? .white : BrainwalletColor.grape)
                        .frame(maxWidth: .infinity,
                               maxHeight: .infinity)
                        .padding()
                }
            }
        }
        .padding(.all, 2.0)
        .disabled(index == -1)
        .accessibilityIdentifier(index >= 0 ? "passcodeKey\(index)" : (index == -2 ? "passcodeKeyDelete" : ""))
    }
}

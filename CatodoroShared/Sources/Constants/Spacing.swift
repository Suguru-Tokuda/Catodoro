//
//  Spacing.swift
//  CatodoroShared
//
//  Created by Suguru Tokuda on 11/11/26.
//

import CoreGraphics

/// Layout values shared by the app and the widget extension: stack spacing,
/// margins, insets and padding, plus fixed view sizes (icons, buttons, artwork,
/// sheets). Named by value so a token reads the same wherever it's used.
public enum Spacing {
    /// Thin separator lines.
    public static let hairline: CGFloat = 0.5

    public static let space1: CGFloat = 1
    public static let space2: CGFloat = 2
    public static let space4: CGFloat = 4
    public static let space5: CGFloat = 5
    public static let space8: CGFloat = 8
    public static let space10: CGFloat = 10
    public static let space12: CGFloat = 12
    public static let space16: CGFloat = 16
    public static let space18: CGFloat = 18
    public static let space20: CGFloat = 20
    public static let space22: CGFloat = 22
    public static let space24: CGFloat = 24
    public static let space26: CGFloat = 26
    public static let space28: CGFloat = 28
    public static let space30: CGFloat = 30
    public static let space32: CGFloat = 32
    public static let space36: CGFloat = 36
    public static let space44: CGFloat = 44
    public static let space48: CGFloat = 48
    public static let space52: CGFloat = 52
    public static let space56: CGFloat = 56
    public static let space60: CGFloat = 60
    public static let space64: CGFloat = 64
    public static let space65: CGFloat = 65
    public static let space66: CGFloat = 66
    public static let space72: CGFloat = 72
    public static let space76: CGFloat = 76
    public static let space80: CGFloat = 80
    public static let space90: CGFloat = 90
    public static let space96: CGFloat = 96
    public static let space140: CGFloat = 140
    public static let space150: CGFloat = 150
    public static let space180: CGFloat = 180
    public static let space190: CGFloat = 190
    public static let space200: CGFloat = 200
    public static let space340: CGFloat = 340
    public static let space420: CGFloat = 420
    public static let space500: CGFloat = 500
    public static let space520: CGFloat = 520
}

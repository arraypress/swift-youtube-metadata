//
//  CountText.swift
//  YouTubeChannel
//
//  Created by David Sherlock on 2026.
//
//  (YouTubeChannel and YouTubeSearch share no code by design, so each keeps a
//  copy of this one function.)
//

import Foundation

enum CountText {

    /// The number in a rounded count string, so results can be sorted and
    /// filtered: "105K subscribers" → 105_000, "12.1M subscribers" →
    /// 12_100_000, "116 thousand subscribers" → 116_000, "1,234 videos" → 1_234.
    /// Returns nil when the text doesn't start with a number ("No videos").
    ///
    /// The figure is only as exact as YouTube's rounding: "12.1M" covers
    /// 12,050,000–12,149,999.
    static func value(_ text: String?) -> Int? {
        guard let text,
              let match = text.firstMatch(of: /^\s*([0-9][0-9.,]*)\s*(k|m|b|thousand|million|billion)?\b/.ignoresCase())
        else { return nil }
        guard let number = Double(match.1.replacingOccurrences(of: ",", with: "")) else { return nil }
        let scale: Double = switch match.2?.lowercased() {
        case "k", "thousand": 1_000
        case "m", "million": 1_000_000
        case "b", "billion": 1_000_000_000
        default: 1
        }
        return Int((number * scale).rounded())
    }
}

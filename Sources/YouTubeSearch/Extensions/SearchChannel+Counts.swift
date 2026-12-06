//
//  SearchChannel+Counts.swift
//  YouTubeSearch
//
//  Created by David Sherlock on 2026.
//

import Foundation

extension SearchChannel {

    /// ``subscriberText`` as a number ("105K subscribers" → 105_000), for
    /// sorting and filtering. As exact as YouTube's rounding; nil when the
    /// count is hidden.
    public var subscriberCount: Int? { CountText.value(subscriberText) }
}

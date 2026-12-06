//
//  ChannelInfo+Counts.swift
//  YouTubeChannel
//
//  Created by David Sherlock on 2026.
//

import Foundation

extension ChannelInfo {

    /// ``subscriberText`` as a number ("12.1M subscribers" → 12_100_000), for
    /// sorting and filtering. As exact as YouTube's rounding; nil when the
    /// count is hidden.
    public var subscriberCount: Int? { CountText.value(subscriberText) }

    /// ``videoCountText`` as a number ("608 videos" → 608).
    public var videoCount: Int? { CountText.value(videoCountText) }
}

//
//  SearchChannel.swift
//  YouTubeSearch
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// One channel in a set of channel search results.
///
/// This is how to find a channel by its *name*: handles are unique but names
/// are not, and a guessed handle can land on an unrelated channel that happens
/// to own it. Search returns every channel called "Futurescapes", each with its
/// real handle and subscriber count, so the right one can be picked.
///
/// Figures are the rounded strings the results page shows ("105K subscribers").
public struct SearchChannel: Codable, Equatable, Sendable, Identifiable {

    /// The channel ID (`UC…`).
    public let id: String

    /// The channel's display name.
    public let title: String

    /// The channel's handle, e.g. `"@Futurescapes-SciFiAmbience"`.
    public let handle: String?

    /// Subscriber count as shown, e.g. `"105K subscribers"`. Absent when the
    /// channel hides it.
    public let subscriberText: String?

    /// The description snippet shown beneath the result, when present.
    public let description: String?

    /// The largest available avatar URL.
    public let thumbnailUrl: String?

    public init(
        id: String,
        title: String,
        handle: String? = nil,
        subscriberText: String? = nil,
        description: String? = nil,
        thumbnailUrl: String? = nil
    ) {
        self.id = id
        self.title = title
        self.handle = handle
        self.subscriberText = subscriberText
        self.description = description
        self.thumbnailUrl = thumbnailUrl
    }

    /// The channel's URL: by handle when known, otherwise by ID.
    public var url: URL? {
        URL(string: "https://www.youtube.com/" + (handle ?? "channel/\(id)"))
    }
}

//
//  SearchParser.swift
//  YouTubeSearch
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Turns InnerTube search JSON into ``SearchVideo`` and ``SearchChannel`` values.
enum SearchParser {

    /// One page of results plus the token that fetches the next.
    struct Page {
        let videos: [SearchVideo]
        var channels: [SearchChannel] = []
        let nextToken: String?
    }

    // MARK: - Parsing

    /// Collects every video result in the tree, in document order.
    ///
    /// Results are spread across several `itemSectionRenderer` sections —
    /// promoted slots, "people also watched" shelves, and the results proper —
    /// and YouTube reorders them freely. Collecting every `videoRenderer`
    /// wherever it sits survives that; a hard-coded key path does not.
    static func parse(_ root: [String: Any]) -> Page {
        var videos: [SearchVideo] = []
        var seen = Set<String>()

        for renderer in JSONNav.all("videoRenderer", in: root) {
            guard let video = parseVideo(renderer), seen.insert(video.id).inserted else { continue }
            videos.append(video)
        }

        var channels: [SearchChannel] = []
        var seenChannels = Set<String>()
        // YouTube serves channel results in either shape, chosen per request.
        let lockups = JSONNav.all("lockupViewModel", in: root).compactMap(parseChannelLockup)
        let renderers = JSONNav.all("channelRenderer", in: root).compactMap(parseChannelRenderer)
        for channel in lockups + renderers where seenChannels.insert(channel.id).inserted {
            channels.append(channel)
        }

        return Page(videos: videos, channels: channels, nextToken: continuationToken(in: root))
    }

    // MARK: - Channel

    /// Reads a channel result. Channel search returns `lockupViewModel`s with
    /// `contentType == "LOCKUP_CONTENT_TYPE_CHANNEL"` and the channel ID in
    /// `contentId`. The first metadata row holds the handle and subscriber
    /// count (`"@Futurescapes-SciFiAmbience"`, `"105K subscribers"`); a row
    /// marked `METADATA_ROW_CONTENT_TYPE_DESCRIPTION` holds the snippet.
    static func parseChannelLockup(_ lockup: [String: Any]) -> SearchChannel? {
        guard lockup["contentType"] as? String == "LOCKUP_CONTENT_TYPE_CHANNEL",
              let id = lockup["contentId"] as? String, !id.isEmpty else { return nil }
        let meta = JSONNav.first("lockupMetadataViewModel", in: lockup["metadata"]) as? [String: Any]
        guard let title = JSONNav.text(meta?["title"]) else { return nil }

        var handle: String?
        var subscriberText: String?
        var description: String?
        let rows = JSONNav.first("metadataRows", in: meta?["metadata"]) as? [[String: Any]] ?? []
        for row in rows {
            let parts = row["metadataParts"] as? [[String: Any]] ?? []
            let texts = parts.compactMap { JSONNav.text($0["text"]) }
            if JSONNav.string("contentType", in: row["lockupContentMetadataRowExtension"]) == "METADATA_ROW_CONTENT_TYPE_DESCRIPTION" {
                description = description ?? texts.joined(separator: " ")
                continue
            }
            for (part, text) in zip(parts, texts) {
                if handle == nil, text.hasPrefix("@") {
                    handle = text
                } else if subscriberText == nil, text.lowercased().contains("subscriber") {
                    subscriberText = text
                } else if subscriberText == nil,
                          let label = part["accessibilityLabel"] as? String,
                          label.lowercased().contains("subscriber") {
                    // Icon-compacted text ("105K" beside a person icon): the
                    // noun is only in the accessibility label.
                    subscriberText = label
                }
            }
        }

        return SearchChannel(
            id: id,
            title: title,
            handle: handle,
            subscriberText: subscriberText,
            description: description.map { $0.replacingOccurrences(of: "\u{00A0}", with: " ") },
            thumbnailUrl: bestImage(in: lockup["contentImage"])
        )
    }

    /// Reads a channel result in the older `channelRenderer` shape.
    ///
    /// Its field names don't match their contents: `subscriberCountText`
    /// usually holds the handle (`"@cryochamberlabel"`) and `videoCountText`
    /// the subscriber count (`"430K subscribers"`) — except on "- Topic"
    /// channels, which have no handle and put the count in
    /// `subscriberCountText`. So both are read and sorted by content.
    static func parseChannelRenderer(_ renderer: [String: Any]) -> SearchChannel? {
        guard let id = renderer["channelId"] as? String, !id.isEmpty,
              let title = JSONNav.text(renderer["title"]) else { return nil }

        var handle: String?
        var subscriberText: String?
        for text in [renderer["subscriberCountText"], renderer["videoCountText"]].compactMap(JSONNav.text) {
            if handle == nil, text.hasPrefix("@") { handle = text }
            else if subscriberText == nil, text.lowercased().contains("subscriber") { subscriberText = text }
        }
        if handle == nil,
           let base = JSONNav.string("canonicalBaseUrl", in: renderer["navigationEndpoint"]),
           base.hasPrefix("/@") {
            handle = String(base.dropFirst()).removingPercentEncoding
        }

        return SearchChannel(
            id: id,
            title: title,
            handle: handle,
            subscriberText: subscriberText,
            description: JSONNav.text(renderer["descriptionSnippet"]),
            thumbnailUrl: bestThumbnail(in: renderer["thumbnail"]).map { $0.hasPrefix("//") ? "https:" + $0 : $0 }
        )
    }

    /// The widest `sources` entry in a view-model image (avatars use
    /// `sources` with `url`/`width`, not the older `thumbnails`).
    private static func bestImage(in container: Any?) -> String? {
        guard let sources = JSONNav.first("sources", in: container) as? [[String: Any]] else { return nil }
        let widest = sources.max { (($0["width"] as? Int) ?? 0) < (($1["width"] as? Int) ?? 0) }
        guard let url = widest?["url"] as? String else { return nil }
        return url.hasPrefix("//") ? "https:" + url : url
    }

    // MARK: - Video

    private static func parseVideo(_ renderer: [String: Any]) -> SearchVideo? {
        guard let id = renderer["videoId"] as? String, !id.isEmpty,
              let title = JSONNav.text(renderer["title"]) else { return nil }

        let author = JSONNav.text(renderer["ownerText"])
            ?? JSONNav.text(renderer["longBylineText"])
            ?? JSONNav.text(renderer["shortBylineText"])
            ?? ""

        let channelId = JSONNav.string("browseId", in: renderer["ownerText"])
            ?? JSONNav.string("browseId", in: renderer["longBylineText"])

        // The snippet lives under `detailedMetadataSnippets` on the results page
        // and under `descriptionSnippet` in continuation responses.
        let description = JSONNav.text(JSONNav.first("snippetText", in: renderer["detailedMetadataSnippets"]))
            ?? JSONNav.text(renderer["descriptionSnippet"])

        return SearchVideo(
            id: id,
            title: title,
            author: author,
            channelId: channelId,
            lengthText: JSONNav.text(renderer["lengthText"]),
            viewCountText: JSONNav.text(renderer["viewCountText"]),
            publishedText: JSONNav.text(renderer["publishedTimeText"]),
            description: description,
            thumbnailUrl: bestThumbnail(in: renderer["thumbnail"]),
            isLive: isLive(renderer)
        )
    }

    // MARK: - Helpers

    /// Whether the result is a live broadcast.
    ///
    /// Live results carry a `LIVE` badge and no duration, so the badge is the
    /// reliable signal — a missing `lengthText` alone also matches premieres and
    /// the occasional malformed result.
    private static func isLive(_ renderer: [String: Any]) -> Bool {
        for badge in JSONNav.all("metadataBadgeRenderer", in: renderer["badges"]) {
            if let style = badge["style"] as? String, style.contains("LIVE") { return true }
        }
        for overlay in JSONNav.all("thumbnailOverlayTimeStatusRenderer", in: renderer["thumbnailOverlays"]) {
            if let style = overlay["style"] as? String, style.contains("LIVE") { return true }
        }
        return false
    }

    /// The widest thumbnail offered.
    private static func bestThumbnail(in container: Any?) -> String? {
        guard let thumbnails = JSONNav.first("thumbnails", in: container) as? [[String: Any]] else {
            return nil
        }
        let widest = thumbnails.max {
            (($0["width"] as? Int) ?? 0) < (($1["width"] as? Int) ?? 0)
        }
        return widest?["url"] as? String
    }

    /// The token that fetches the next page, if there is one.
    private static func continuationToken(in root: Any?) -> String? {
        for renderer in JSONNav.all("continuationItemRenderer", in: root) {
            if let token = JSONNav.string("token", in: renderer) { return token }
        }
        return nil
    }
}

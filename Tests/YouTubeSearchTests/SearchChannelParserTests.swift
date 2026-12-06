//
//  SearchChannelParserTests.swift
//  YouTubeSearchTests
//
//  Fixtures follow the channel-search response captured 2026-12-06
//  (`/results?search_query=futurescapes&sp=EgIQAg%3D%3D`), trimmed to the keys
//  the parser reads.
//

import XCTest
@testable import YouTubeSearch

final class SearchChannelParserTests: XCTestCase {

    static func channelLockup(
        id: String,
        title: String,
        parts: [[String: Any]],
        description: String? = nil,
        contentType: String = "LOCKUP_CONTENT_TYPE_CHANNEL"
    ) -> [String: Any] {
        var rows: [[String: Any]] = [["metadataParts": parts]]
        if let description {
            rows.append([
                "metadataParts": [["text": ["content": description], "maxLines": 2]],
                "lockupContentMetadataRowExtension": ["contentType": "METADATA_ROW_CONTENT_TYPE_DESCRIPTION"]
            ])
        }
        return ["richItemRenderer": ["content": ["lockupViewModel": [
            "contentId": id,
            "contentType": contentType,
            "contentImage": ["decoratedAvatarViewModel": ["avatar": ["avatarViewModel": ["image": ["sources": [
                ["url": "//yt3.example/s88", "width": 88],
                ["url": "//yt3.example/s176", "width": 176]
            ]]]]]],
            "metadata": ["lockupMetadataViewModel": [
                "title": ["content": title],
                "metadata": ["contentMetadataViewModel": ["metadataRows": rows, "delimiter": " • "]]
            ]]
        ]]]]
    }

    func testParsesChannelResultsInOrder() {
        let root: [String: Any] = ["contents": ["sectionListRenderer": ["contents": [["itemSectionRenderer": ["contents": [
            Self.channelLockup(
                id: "UCDyghjHud0sexPHxs5qPXUQ",
                title: "Futurescapes",
                parts: [
                    ["text": ["content": "@Futurescapes-SciFiAmbience"]],
                    ["text": ["content": "105K subscribers"], "accessibilityLabel": "105 thousand subscribers"]
                ],
                description: "Futurescapes is an immersive music experience by video game composer\u{00A0}..."
            ),
            Self.channelLockup(
                id: "UCmdMfsouwVQmlZBEqadivdw",
                title: "Futurescapes | Sleep",
                parts: [
                    ["text": ["content": "@Futurescapes-SleepAmbience"]],
                    ["text": ["content": "6.32K subscribers"]]
                ]
            ),
            // A video lockup in the same results must not become a channel.
            Self.channelLockup(id: "dQw4w9WgXcQ", title: "A video", parts: [], contentType: "LOCKUP_CONTENT_TYPE_VIDEO")
        ]]]]]]]

        let channels = SearchParser.parse(root).channels
        XCTAssertEqual(channels.map(\.id), ["UCDyghjHud0sexPHxs5qPXUQ", "UCmdMfsouwVQmlZBEqadivdw"])

        let first = channels[0]
        XCTAssertEqual(first.title, "Futurescapes")
        XCTAssertEqual(first.handle, "@Futurescapes-SciFiAmbience")
        XCTAssertEqual(first.subscriberText, "105K subscribers")
        XCTAssertEqual(first.description, "Futurescapes is an immersive music experience by video game composer ...")
        XCTAssertEqual(first.thumbnailUrl, "https://yt3.example/s176")
        XCTAssertEqual(first.url?.absoluteString, "https://www.youtube.com/@Futurescapes-SciFiAmbience")
        XCTAssertNil(channels[1].description)
    }

    func testHiddenSubscriberCountIsNil() throws {
        let lockup = Self.channelLockup(
            id: "UCROJapZNiCX2zbl_-NWansA",
            title: "FutureScapes AI",
            parts: [["text": ["content": "@futurescapes_ai"]]]
        )
        let parsed = try XCTUnwrap(SearchParser.parse(lockup).channels.first)
        XCTAssertEqual(parsed.handle, "@futurescapes_ai")
        XCTAssertNil(parsed.subscriberText)
    }

    func testSubscriberCountFallsBackToAccessibilityLabel() throws {
        // Icon-compacted count: the noun exists only in the label.
        let lockup = Self.channelLockup(
            id: "UCx",
            title: "Compact",
            parts: [
                ["text": ["content": "@compact"]],
                ["text": ["content": "105K"], "accessibilityLabel": "105 thousand subscribers"]
            ]
        )
        let parsed = try XCTUnwrap(SearchParser.parse(lockup).channels.first)
        XCTAssertEqual(parsed.subscriberText, "105 thousand subscribers")
    }

    // MARK: - Older channelRenderer shape (also served, per request)

    func testChannelRendererSortsMislabelledFields() throws {
        // As captured for "cryo chamber": handle in subscriberCountText,
        // subscriber count in videoCountText.
        let root: [String: Any] = ["contents": [["channelRenderer": [
            "channelId": "UCVHOgH4XEyYx-ZEaya1XqCQ",
            "title": ["simpleText": "Cryo Chamber"],
            "subscriberCountText": ["simpleText": "@cryochamberlabel"],
            "videoCountText": [
                "accessibility": ["accessibilityData": ["label": "430 thousand subscribers"]],
                "simpleText": "430K subscribers"
            ],
            "descriptionSnippet": ["runs": [["text": "Cryo Chamber", "bold": true], ["text": " is a Dark Ambient Music label"]]],
            "thumbnail": ["thumbnails": [["url": "//yt3.example/s88", "width": 88], ["url": "//yt3.example/s176", "width": 176]]],
            "navigationEndpoint": ["browseEndpoint": ["browseId": "UCVHOgH4XEyYx-ZEaya1XqCQ", "canonicalBaseUrl": "/@cryochamberlabel"]]
        ]]]]
        let channel = try XCTUnwrap(SearchParser.parse(root).channels.first)
        XCTAssertEqual(channel.id, "UCVHOgH4XEyYx-ZEaya1XqCQ")
        XCTAssertEqual(channel.title, "Cryo Chamber")
        XCTAssertEqual(channel.handle, "@cryochamberlabel")
        XCTAssertEqual(channel.subscriberText, "430K subscribers")
        XCTAssertEqual(channel.description, "Cryo Chamber is a Dark Ambient Music label")
        XCTAssertEqual(channel.thumbnailUrl, "https://yt3.example/s176")
    }

    func testChannelRendererTopicChannelHasCountButNoHandle() throws {
        // "- Topic" channels: count in subscriberCountText, no handle anywhere.
        let root: [String: Any] = ["contents": [["channelRenderer": [
            "channelId": "UC2ZnFl3DqULfwkbunckHe5Q",
            "title": ["simpleText": "Cryo Chamber - Topic"],
            "subscriberCountText": ["simpleText": "7.55K subscribers"],
            "navigationEndpoint": ["browseEndpoint": ["canonicalBaseUrl": "/channel/UC2ZnFl3DqULfwkbunckHe5Q"]]
        ]]]]
        let channel = try XCTUnwrap(SearchParser.parse(root).channels.first)
        XCTAssertNil(channel.handle)
        XCTAssertEqual(channel.subscriberText, "7.55K subscribers")
        XCTAssertEqual(channel.url?.absoluteString, "https://www.youtube.com/channel/UC2ZnFl3DqULfwkbunckHe5Q")
    }

    func testChannelRendererHandleFallsBackToPercentDecodedCanonicalURL() throws {
        let root: [String: Any] = ["contents": [["channelRenderer": [
            "channelId": "UCz",
            "title": ["simpleText": "李超凡"],
            "videoCountText": ["simpleText": "3 subscribers"],
            "navigationEndpoint": ["browseEndpoint": ["canonicalBaseUrl": "/@%E6%9D%8E%E8%B6%85%E5%87%A1-y3v"]]
        ]]]]
        let channel = try XCTUnwrap(SearchParser.parse(root).channels.first)
        XCTAssertEqual(channel.handle, "@李超凡-y3v")
        XCTAssertEqual(channel.subscriberText, "3 subscribers")
    }

    func testURLFallsBackToChannelID() {
        XCTAssertEqual(
            SearchChannel(id: "UCabc", title: "x").url?.absoluteString,
            "https://www.youtube.com/channel/UCabc"
        )
    }

    func testChannelFilterParameter() {
        // The wire value YouTube's own "Channels" filter chip sends.
        XCTAssertEqual(SearchFilters(type: .channel).parameter, "EgIQAg==")
    }
}

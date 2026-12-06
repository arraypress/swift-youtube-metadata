//
//  CountTextTests.swift
//  YouTubeSearchTests
//
//  Strings as YouTube showed them on 2026-12-06.
//

import XCTest
@testable import YouTubeSearch

final class CountTextTests: XCTestCase {

    func testRoundedSuffixes() {
        XCTAssertEqual(CountText.value("105K subscribers"), 105_000)
        XCTAssertEqual(CountText.value("12.1M subscribers"), 12_100_000)
        XCTAssertEqual(CountText.value("1.04M subscribers"), 1_040_000)
        XCTAssertEqual(CountText.value("3.43K subscribers"), 3_430)
        XCTAssertEqual(CountText.value("2.5B views"), 2_500_000_000)
    }

    func testSpelledOutScalesFromAccessibilityLabels() {
        XCTAssertEqual(CountText.value("116 thousand subscribers"), 116_000)
        XCTAssertEqual(CountText.value("12.1 million subscribers"), 12_100_000)
    }

    func testPlainAndGroupedNumbers() {
        XCTAssertEqual(CountText.value("1 subscriber"), 1)
        XCTAssertEqual(CountText.value("608 videos"), 608)
        XCTAssertEqual(CountText.value("1,234 videos"), 1_234)
    }

    func testNoNumberIsNil() {
        XCTAssertNil(CountText.value(nil))
        XCTAssertNil(CountText.value("No videos"))
        XCTAssertNil(CountText.value("@cryochamberlabel"))
        // "Kids" must not read as a K suffix on a bare word.
        XCTAssertNil(CountText.value("Kids channel"))
    }

    func testSuffixMustEndTheNumberWord() {
        // "3 months" is 3, not 3 million.
        XCTAssertEqual(CountText.value("3 months ago"), 3)
    }
}

final class SearchChannelCountTests: XCTestCase {
    func testSubscriberCountIsSortable() {
        let channels = [
            SearchChannel(id: "a", title: "Cryo Crypt", subscriberText: "67.2K subscribers"),
            SearchChannel(id: "b", title: "Cryo Chamber", subscriberText: "430K subscribers"),
            SearchChannel(id: "c", title: "Hidden", subscriberText: nil),
        ]
        XCTAssertEqual(channels.sorted { ($0.subscriberCount ?? -1) > ($1.subscriberCount ?? -1) }.map(\.id), ["b", "a", "c"])
    }
}

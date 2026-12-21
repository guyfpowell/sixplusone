//
//  SixPlusOneUITests.swift
//  SixPlusOneUITests
//
//  Created by Guy Powell on 21/12/2026.
//

import Testing
import XCUIAutomation

@MainActor
struct SixPlusOneUITests {
    let app = XCUIApplication()

    init() {
        // UI tests must launch the application that they test.
        app.launch()
    }

    @Test func example() {
        // Use APIs like `#expect(...)` to check expected conditions.

        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation

        // Swift Testing Documentation
        // https://developer.apple.com/documentation/testing
    }

}

//
//  SceneTests.swift
//  BrainwalletUnitTests
//
//  Created by Kerry Washington on 10/02/2026.
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//
import XCTest
import SpriteKit
@testable import brainwallet

class FallinSceneTests: XCTestCase {
        
        var scene: FallinScene!
         

        override func setUp() {
            super.setUp()
            scene = FallinScene(size: CGSize(width: 375, height: 667))
        }
        
        override func tearDown() {
            scene = nil
            super.tearDown()
        }
        
        // MARK: - makeDot() Tests
        
        func testMakeDot_RemovesAllChildrenWhenLimitReached() {
            // Given - manually add 12 children to trigger the removal logic
            for _ in 0..<12 {
                let label = SKLabelNode(text: "🎨")
                scene.addChild(label)
            }
            
            XCTAssertEqual(scene.children.count, 12, "Should start with 12 children")
            
            let expectation = self.expectation(description: "Wait for removal")
            
            // When
            scene.makeDot()
            
            // Then - the delay is 2 seconds, so wait a bit longer
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                expectation.fulfill()
            }
            
            waitForExpectations(timeout: 10.0)
            
            // After removal and adding one new dot
            XCTAssertLessThan(scene.children.count, 12, "Should have removed children and started fresh")
        }
    }

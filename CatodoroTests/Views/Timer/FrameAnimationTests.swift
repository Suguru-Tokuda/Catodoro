//
//  FrameAnimationTests.swift
//  CatodoroTests
//

import XCTest
import UIKit
@testable import Catodoro

final class FrameAnimationTests: XCTestCase {
    func test_frameNamesAreZeroPaddedFromFirstIndex() {
        let run = FrameAnimation(namePrefix: "cat-run-", frameCount: 3, fps: 8)
        XCTAssertEqual(run.frameNames, ["cat-run-001", "cat-run-002", "cat-run-003"])

        let custom = FrameAnimation(namePrefix: "x-", frameCount: 2, fps: 1, firstIndex: 9, digits: 2)
        XCTAssertEqual(custom.frameNames, ["x-09", "x-10"])
    }

    func test_catalogAnimationsResolveEveryFrameInTheAssetCatalog() {
        for animation in [FrameAnimation.catRun, .catRest, .catDone] {
            XCTAssertGreaterThan(animation.frameCount, 0, animation.namePrefix)
            for name in animation.frameNames {
                XCTAssertNotNil(UIImage(named: name), "Missing asset \(name)")
            }
            // One past the last frame should not exist, so frameCount matches the catalog exactly.
            let next = FrameAnimation(namePrefix: animation.namePrefix, frameCount: 1, fps: 1,
                                      firstIndex: animation.firstIndex + animation.frameCount)
            XCTAssertNil(UIImage(named: next.frameNames[0]), "\(animation.namePrefix) has more frames than frameCount")
        }
    }

    func test_catalogAnimationsLoopAtAPositiveFrameRate() {
        for animation in [FrameAnimation.catRun, .catRest, .catDone] {
            XCTAssertEqual(animation.repeatCount, 0, animation.namePrefix)
            XCTAssertGreaterThan(animation.fps, 0, animation.namePrefix)
        }
    }

    func test_equalityComparesAllFields() {
        XCTAssertEqual(FrameAnimation.catRun, FrameAnimation(namePrefix: "cat-run-", frameCount: FrameAnimation.catRun.frameCount,
                                                             fps: FrameAnimation.catRun.fps))
        XCTAssertNotEqual(FrameAnimation.catRun, FrameAnimation.catDone)
    }
}

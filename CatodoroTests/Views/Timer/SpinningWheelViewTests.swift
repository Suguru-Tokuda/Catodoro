//
//  SpinningWheelViewTests.swift
//  CatodoroTests
//

import XCTest
import UIKit
@testable import Catodoro

final class SpinningWheelViewTests: XCTestCase {
    func test_startAddsOneInfiniteClockwiseRotation() throws {
        let wheel = SpinningWheelView()
        let hooks = wheel.testHooks

        wheel.startAnimation()
        wheel.startAnimation()

        let layer = hooks.imageView.layer
        XCTAssertEqual(layer.animationKeys(), [hooks.animationKey], "Starting twice must not stack animations")
        let spin = try XCTUnwrap(layer.animation(forKey: hooks.animationKey) as? CABasicAnimation)
        XCTAssertEqual(spin.keyPath, "transform.rotation.z")
        XCTAssertEqual(spin.fromValue as? Double, 0)
        XCTAssertEqual(try XCTUnwrap(spin.toValue as? CGFloat), .pi * 2, accuracy: 0.0001)
        XCTAssertEqual(spin.duration, wheel.baseDuration)
        XCTAssertEqual(spin.repeatCount, .infinity)
        XCTAssertFalse(spin.isRemovedOnCompletion)
        XCTAssertEqual(layer.speed, 1)
    }

    func test_pauseFreezesAndStartResumes() {
        let wheel = SpinningWheelView()
        let layer = wheel.testHooks.imageView.layer
        wheel.startAnimation()

        wheel.pauseAnimation()
        XCTAssertEqual(layer.speed, 0)
        let pausedOffset = layer.timeOffset
        wheel.pauseAnimation()
        XCTAssertEqual(layer.timeOffset, pausedOffset, "Pausing twice keeps the first frozen angle")
        XCTAssertNotNil(layer.animation(forKey: wheel.testHooks.animationKey))

        wheel.startAnimation()
        XCTAssertEqual(layer.speed, 1)
        XCTAssertEqual(layer.timeOffset, 0)
        XCTAssertNotNil(layer.animation(forKey: wheel.testHooks.animationKey))
    }

    func test_stopRemovesTheRotationAndResetsTiming() {
        let wheel = SpinningWheelView()
        let layer = wheel.testHooks.imageView.layer
        wheel.startAnimation()
        wheel.pauseAnimation()

        wheel.stopAnimation()

        XCTAssertNil(layer.animationKeys())
        XCTAssertEqual(layer.speed, 1)
        XCTAssertEqual(layer.timeOffset, 0)
        XCTAssertEqual(layer.beginTime, 0)
    }

    func test_setSpeedWhilePausedStaysPausedThenResumesAtNewSpeed() {
        let wheel = SpinningWheelView()
        let layer = wheel.testHooks.imageView.layer
        wheel.startAnimation()

        wheel.setSpeed(1.5)
        XCTAssertEqual(layer.speed, 1.5)

        wheel.pauseAnimation()
        wheel.setSpeed(2)
        XCTAssertEqual(layer.speed, 0)

        wheel.startAnimation()
        XCTAssertEqual(layer.speed, 2)
    }

    func test_wheelImageDoesNotPushLayout() {
        let imageView = SpinningWheelView().testHooks.imageView
        XCTAssertNotNil(imageView.image)
        XCTAssertEqual(imageView.contentMode, .scaleAspectFit)
        for axis in [NSLayoutConstraint.Axis.horizontal, .vertical] {
            XCTAssertLessThan(imageView.contentCompressionResistancePriority(for: axis), .defaultHigh)
            XCTAssertLessThan(imageView.contentHuggingPriority(for: axis), .defaultHigh)
        }
    }
}

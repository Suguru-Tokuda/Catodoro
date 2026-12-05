//
//  FrameAnimationViewTests.swift
//  CatodoroTests
//

import XCTest
import UIKit
@testable import Catodoro

final class FrameAnimationViewTests: XCTestCase {
    /// UIImageView only runs its frame animation while it is in a window.
    private func makeViewInWindow() -> (FrameAnimationView, UIWindow) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
        let view = FrameAnimationView(frame: CGRect(x: 0, y: 0, width: 100, height: 60))
        window.addSubview(view)
        window.isHidden = false
        return (view, window)
    }

    func test_configureLoadsFramesTimingAndFirstFrame() throws {
        let (view, window) = makeViewInWindow()
        defer { window.isHidden = true }

        view.configure(with: .catRun)

        let frames = try XCTUnwrap(view.animationImages)
        XCTAssertEqual(view.animation, .catRun)
        XCTAssertEqual(frames.count, FrameAnimation.catRun.frameCount)
        XCTAssertEqual(view.animationDuration,
                       Double(FrameAnimation.catRun.frameCount) / FrameAnimation.catRun.fps, accuracy: 0.0001)
        XCTAssertEqual(view.animationRepeatCount, FrameAnimation.catRun.repeatCount)
        XCTAssertTrue(view.image === frames.first)
        XCTAssertEqual(view.contentMode, .scaleAspectFit)
        XCTAssertFalse(view.isAnimating)
    }

    func test_configuringTheSameAnimationAgainDoesNotReloadOrStop() throws {
        let (view, window) = makeViewInWindow()
        defer { window.isHidden = true }

        view.configure(with: .catRun)
        let firstFrame = try XCTUnwrap(view.animationImages?.first)
        view.startAnimation()
        view.configure(with: .catRun)

        XCTAssertTrue(view.animationImages?.first === firstFrame)
        XCTAssertTrue(view.isAnimating)
    }

    func test_configuringADifferentAnimationStopsAndReplacesFrames() {
        let (view, window) = makeViewInWindow()
        defer { window.isHidden = true }

        view.configure(with: .catRun)
        view.startAnimation()
        view.pauseAnimation()
        view.configure(with: .catDone)

        XCTAssertEqual(view.animation, .catDone)
        XCTAssertEqual(view.animationImages?.count, FrameAnimation.catDone.frameCount)
        XCTAssertFalse(view.isAnimating)
        XCTAssertEqual(view.layer.speed, 1, "A paused layer must not carry over into the new animation")
        XCTAssertEqual(view.layer.timeOffset, 0)
    }

    func test_startPauseResumeAndStop() {
        let (view, window) = makeViewInWindow()
        defer { window.isHidden = true }
        view.configure(with: .catRun)

        view.startAnimation()
        XCTAssertTrue(view.isAnimating)
        XCTAssertEqual(view.layer.speed, 1)

        view.pauseAnimation()
        XCTAssertEqual(view.layer.speed, 0)
        let pausedOffset = view.layer.timeOffset
        view.pauseAnimation()
        XCTAssertEqual(view.layer.timeOffset, pausedOffset, "Pausing twice keeps the first frozen time")

        view.startAnimation()
        XCTAssertTrue(view.isAnimating)
        XCTAssertEqual(view.layer.speed, 1)
        XCTAssertEqual(view.layer.timeOffset, 0)

        view.stopAnimation()
        XCTAssertFalse(view.isAnimating)
        XCTAssertEqual(view.layer.speed, 1)
        XCTAssertEqual(view.layer.timeOffset, 0)
        XCTAssertEqual(view.layer.beginTime, 0)
    }

    func test_setSpeedWhilePausedStaysPausedThenResumesAtNewSpeed() {
        let (view, window) = makeViewInWindow()
        defer { window.isHidden = true }
        view.configure(with: .catRun)
        view.startAnimation()

        view.setSpeed(1.5)
        XCTAssertEqual(view.layer.speed, 1.5)

        view.pauseAnimation()
        view.setSpeed(2)
        XCTAssertEqual(view.layer.speed, 0)

        view.startAnimation()
        XCTAssertEqual(view.layer.speed, 2)
    }

    func test_frameImagesDoNotAffectLayout() {
        let view = FrameAnimationView()
        view.configure(with: .catRun)
        XCTAssertEqual(view.intrinsicContentSize,
                       CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric))
    }
}

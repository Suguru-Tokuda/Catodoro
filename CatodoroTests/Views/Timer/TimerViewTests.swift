//
//  TimerViewTests.swift
//  CatodoroTests
//
//  Created by Suguru Tokuda on 10/10/26.
//

import CatodoroShared
import XCTest
@testable import Catodoro

final class TimerViewTests: XCTestCase {
    func test_skipBreakButtonAcceptsTouchesAcrossFullWidthAndHeight() {
        for width: CGFloat in [320, 430] {
            let view = TimerView(frame: CGRect(x: 0, y: 0, width: width, height: 1200))
            view.configure(state(isBreak: true))
            view.layoutIfNeeded()

            let button = view.testHooks.skipBreakButton
            XCTAssertFalse(button.isHidden)
            XCTAssertEqual(button.bounds.width, view.testHooks.primaryButton.bounds.width, accuracy: 0.5)
            XCTAssertGreaterThanOrEqual(button.bounds.height, 52)

            // Probe the padded corners, well outside the centered title.
            for x in [CGFloat(1), button.bounds.maxX - 1] {
                for y in [CGFloat(1), button.bounds.maxY - 1] {
                    let point = button.convert(CGPoint(x: x, y: y), to: view)
                    XCTAssertTrue(view.hitTest(point, with: nil) === button,
                                  "Skip break should receive touches throughout its bounds")
                }
            }

            var skipCount = 0
            view.onSkipBreakTap = { skipCount += 1 }
            button.sendActions(for: .touchUpInside)
            XCTAssertEqual(skipCount, 1)
        }
    }

    func test_catAnimationFollowsEveryPhaseTransition() {
        let view = TimerView(frame: .zero)
        let hooks = view.testHooks

        view.configure(state())
        XCTAssertEqual(hooks.catAnimation, .catRun)
        view.configure(state(status: .paused))
        XCTAssertEqual(hooks.catAnimation, .catRun, "Pausing focus keeps the running cat")
        view.configure(state())
        view.configure(state(isBreak: true))
        XCTAssertEqual(hooks.catAnimation, .catRest, "Focus → break switches while status stays .playing")
        view.configure(state())
        XCTAssertEqual(hooks.catAnimation, .catRun, "Break → focus switches back")
        view.configure(state(status: .finished))
        XCTAssertEqual(hooks.catAnimation, .catDone)
    }

    func test_wheelSpinsDuringFocusFreezesDuringBreakAndStopsWhenFinished() throws {
        try XCTSkipIf(UIAccessibility.isReduceMotionEnabled, "Animations are disabled with Reduce Motion")
        let view = TimerView(frame: .zero)
        let wheel = view.testHooks.spinningWheelView
        let layer = wheel.testHooks.imageView.layer
        let key = wheel.testHooks.animationKey

        view.configure(state())
        XCTAssertNotNil(layer.animation(forKey: key))
        XCTAssertEqual(layer.speed, 1)

        view.configure(state(isBreak: true))
        XCTAssertNotNil(layer.animation(forKey: key))
        XCTAssertEqual(layer.speed, 0)

        view.configure(state())
        XCTAssertEqual(layer.speed, 1)

        view.configure(state(status: .paused))
        XCTAssertEqual(layer.speed, 0)

        view.configure(state(status: .finished))
        XCTAssertNil(layer.animation(forKey: key))
    }

    func test_repeatedTicksInTheSamePhaseDoNotRestartAnimations() throws {
        try XCTSkipIf(UIAccessibility.isReduceMotionEnabled, "Animations are disabled with Reduce Motion")
        let view = TimerView(frame: .zero)
        let layer = view.testHooks.spinningWheelView.testHooks.imageView.layer

        view.configure(state())
        let beginTime = layer.beginTime
        for _ in 0..<5 { view.configure(state()) }

        XCTAssertEqual(layer.speed, 1)
        XCTAssertEqual(layer.beginTime, beginTime)
        XCTAssertEqual(view.testHooks.catAnimation, .catRun)
    }

    func test_ringAndAnimationsFitANarrowScreen() {
        let view = TimerView(frame: CGRect(x: 0, y: 0, width: 320, height: 568))
        view.configure(state())             // loads the 640 px cat frames
        view.layoutIfNeeded()

        let circle = view.testHooks.timerCircleView
        let frame = circle.convert(circle.bounds, to: view)
        XCTAssertGreaterThanOrEqual(frame.minX, -0.5)
        XCTAssertLessThanOrEqual(frame.maxX, 320.5)
        XCTAssertEqual(view.testHooks.primaryButton.bounds.width, 280, accuracy: 0.5)
    }

    private func state(isBreak: Bool = false, status: TimerStatus = .playing) -> TimerPresentationState {
        .init(isBreak: isBreak, status: status, sessionIndex: 2, sessionCount: 4,
              remainingDuration: status == .finished ? 0 : 150, phaseDuration: 300)
    }

    func test_configureSynchronizesCountdownArtworkRingAndActions() {
        let view = TimerView(frame: .zero)
        view.configure(state())
        let hooks = view.testHooks
        XCTAssertEqual(hooks.timerLabel.text, "02:30")
        XCTAssertEqual(hooks.timerCircleView.testHooks.shapeLayer.strokeEnd, 0.5)
        XCTAssertEqual(hooks.primaryButton.configuration?.title, "Pause")
        XCTAssertEqual(hooks.secondaryButton.configuration?.title, "End session")
        XCTAssertEqual(hooks.catAnimation, .catRun)

        view.configure(state(isBreak: true))
        XCTAssertEqual(hooks.catAnimation, .catRest)
        XCTAssertEqual(hooks.timerNameLabel.text, "CATNAP BREAK")
        view.configure(state(status: .paused))
        XCTAssertEqual(hooks.statusLabel.text, "Paused")
        XCTAssertEqual(hooks.primaryButton.configuration?.title, "Resume")
        XCTAssertEqual(hooks.catAnimation, .catRest, "Pausing keeps the current animation frozen")
    }

    func test_completionOffersRepeatAndExitAndRoutesCorrectActions() {
        let view = TimerView(frame: .zero)
        var primaryTaps = 0
        var endTaps = 0
        var backTaps = 0
        view.onPlayPauseButtonTap = { primaryTaps += 1 }
        view.onStopButtonTap = { endTaps += 1 }
        view.onDismissButtonTap = { backTaps += 1 }
        view.configure(state())
        view.testHooks.secondaryButton.sendActions(for: .touchUpInside)
        view.configure(state(status: .finished))
        XCTAssertEqual(view.testHooks.primaryButton.configuration?.title, "Focus again")
        XCTAssertEqual(view.testHooks.secondaryButton.configuration?.title, "Back to routine")
        XCTAssertEqual(view.testHooks.catAnimation, .catDone)
        view.testHooks.primaryButton.sendActions(for: .touchUpInside)
        view.testHooks.secondaryButton.sendActions(for: .touchUpInside)
        XCTAssertEqual(primaryTaps, 1)
        XCTAssertEqual(endTaps, 1)
        XCTAssertEqual(backTaps, 1)
    }

    func test_restartingAfterCompletionImmediatelyRestoresFocusArtwork() {
        let view = TimerView(frame: .zero)
        view.configure(state(status: .finished))
        XCTAssertEqual(view.testHooks.catAnimation, .catDone)
        view.configure(state())
        XCTAssertEqual(view.testHooks.catAnimation, .catRun)
        XCTAssertEqual(view.testHooks.primaryButton.configuration?.title, "Pause")
    }

    func test_wheelSitsCenteredInsideResponsiveRing() {
        let view = TimerView(frame: CGRect(x: 0, y: 0, width: 320, height: 568))
        view.layoutIfNeeded()
        let hooks = view.testHooks
        let circle = hooks.timerCircleView
        let wheel = hooks.spinningWheelView
        XCTAssertLessThanOrEqual(circle.bounds.width, 280)
        XCTAssertGreaterThan(wheel.bounds.width, 0)
        XCTAssertEqual(wheel.bounds.width, wheel.bounds.height, accuracy: 0.5)
        XCTAssertEqual(wheel.center.x, circle.center.x, accuracy: 0.5)
        XCTAssertEqual(wheel.center.y, circle.center.y, accuracy: 0.5)

        // The visible ring is 83.25% of the wheel image; it may tuck up to 2 pt under the stroke.
        let visibleWheelRadius = wheel.bounds.width * 0.8325 / 2
        let ringInnerRadius = circle.bounds.width / 2 - circle.innerEdgeInset
        XCTAssertLessThanOrEqual(visibleWheelRadius, ringInnerRadius + 2.5)
        XCTAssertGreaterThan(visibleWheelRadius, ringInnerRadius - 10)
    }
}

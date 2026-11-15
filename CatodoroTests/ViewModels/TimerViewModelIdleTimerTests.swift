//
//  TimerViewModelIdleTimerTests.swift
//  CatodoroTests
//
//  Created by Suguru Tokuda on 11/13/26.
//

import XCTest
@testable import Catodoro

/// The screen stays awake only while a phase is counting down and the app is active.
/// `idleTimerCalls` records every write, so these tests also check nothing is written twice.
final class TimerViewModelIdleTimerTests: TimerViewModelTestCase {

    // MARK: - Turning it on

    func test_init_expectIdleTimerUntouched() async {
        _ = makeViewModel()
        await settle()

        XCTAssertTrue(idleTimerCalls.isEmpty)
    }

    func test_start_expectScreenKeptAwake() async {
        let model = makeViewModel()

        await start(model)

        XCTAssertEqual(idleTimerCalls, [true])
    }

    func test_attach_runningCycle_expectScreenKeptAwake() async {
        let model = makeViewModel()
        let first = firstSession()
        countdown.session = first

        model.attach(to: first)
        await settle()

        XCTAssertEqual(idleTimerCalls, [true])
    }

    func test_attach_finishedCycle_expectIdleTimerUntouched() async {
        let model = makeViewModel()
        let finished = firstSession().moved(to: 2, state: .alerting)
        countdown.session = finished

        model.attach(to: finished)
        await settle()

        XCTAssertTrue(idleTimerCalls.isEmpty)
    }

    func test_repeatedRunningUpdates_expectWrittenOnce() async {
        let model = makeViewModel()
        let first = await start(model)

        await deliver(first.with(state: .running(endDate: instant + 9)), to: model)
        await deliver(first.with(state: .running(endDate: instant + 8)), to: model)

        XCTAssertEqual(idleTimerCalls, [true])
    }

    func test_phaseChanges_expectStaysAwakeWithoutRewriting() async {
        let model = makeViewModel()
        let first = await start(model)

        await deliver(first.with(state: .alerting), to: model)                         // focus #1 ends
        await deliver(first.moved(to: 1, state: .running(endDate: instant + 5)), to: model)  // break
        await deliver(first.moved(to: 2, state: .running(endDate: instant + 10)), to: model) // focus #2

        XCTAssertTrue(isIdleTimerDisabled)
        XCTAssertEqual(idleTimerCalls, [true])
    }

    // MARK: - Turning it off

    func test_pauseAndResume_expectOffThenOn() async {
        let model = makeViewModel()
        let first = await start(model)

        await deliver(first.with(state: .paused(remaining: 4)), to: model)
        XCTAssertFalse(isIdleTimerDisabled)

        await deliver(first.with(state: .running(endDate: instant + 4)), to: model)
        XCTAssertEqual(idleTimerCalls, [true, false, true])
    }

    func test_lastStepFinished_expectScreenCanSleep() async {
        let model = makeViewModel()
        let first = await start(model)

        await deliver(first.moved(to: 2, state: .alerting), to: model)

        XCTAssertEqual(model.timerStatus, .finished)
        XCTAssertEqual(idleTimerCalls, [true, false])
    }

    func test_userEndsCycle_expectScreenCanSleep() async {
        let model = makeViewModel()
        await start(model)

        model.stopTimer()
        await waitUntil { self.countdown.calls == [.endCycle("")] }
        await deliverEnd(to: model)

        XCTAssertEqual(idleTimerCalls, [true, false])
        XCTAssertEqual(actions, [.stop])
    }

    func test_cycleEndedWhilePaused_expectNoExtraWrite() async {
        let model = makeViewModel()
        let first = await start(model)
        await deliver(first.with(state: .paused(remaining: 4)), to: model)

        await deliverEnd(to: model)

        XCTAssertEqual(idleTimerCalls, [true, false])
    }

    // MARK: - App becoming inactive

    func test_resignActiveWhileRunning_expectOffThenOnWhenActiveAgain() async {
        let model = makeViewModel()
        await start(model)

        setAppActive(false)
        XCTAssertFalse(isIdleTimerDisabled)

        setAppActive(true)
        XCTAssertEqual(idleTimerCalls, [true, false, true])
    }

    func test_becomeActiveWhilePaused_expectStaysOff() async {
        let model = makeViewModel()
        let first = await start(model)
        await deliver(first.with(state: .paused(remaining: 4)), to: model)

        setAppActive(false)
        setAppActive(true)

        XCTAssertEqual(idleTimerCalls, [true, false])
    }

    func test_becomeActiveAfterCycleEnded_expectStaysOff() async {
        let model = makeViewModel()
        await start(model)
        await deliverEnd(to: model)

        setAppActive(false)
        setAppActive(true)

        XCTAssertEqual(idleTimerCalls, [true, false])
    }

    func test_startWhileInactive_expectOnOnlyOnceActive() async {
        let model = makeViewModel()
        setAppActive(false)

        await start(model)
        XCTAssertTrue(idleTimerCalls.isEmpty)

        setAppActive(true)
        XCTAssertEqual(idleTimerCalls, [true])
    }

    func test_updateArrivesWhileInactive_expectStaysOff() async {
        let model = makeViewModel()
        let first = await start(model)
        setAppActive(false)

        await deliver(first.moved(to: 1, state: .running(endDate: instant + 5)), to: model)

        XCTAssertEqual(idleTimerCalls, [true, false])
    }

    // MARK: - Leaving the timer screen

    func test_deinitWhileAwake_expectScreenCanSleep() async {
        var model: TimerViewModel? = makeViewModel()
        await start(model!)
        weak var released = model

        model = nil

        // A fire-and-forget Task from `configure` can hold it for a moment.
        await waitUntil("view model never released") { released == nil }
        await waitUntil { self.idleTimerCalls == [true, false] }
    }

    func test_deinitWhileNotAwake_expectNoWrite() async {
        var model: TimerViewModel? = makeViewModel()
        let first = await start(model!)
        await deliver(first.with(state: .paused(remaining: 4)), to: model!)

        model = nil
        await settle()

        XCTAssertEqual(idleTimerCalls, [true, false])
    }
}

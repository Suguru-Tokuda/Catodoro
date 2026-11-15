//
//  RoutineSelectionTests.swift
//  CatodoroTests
//
//  Created by Suguru Tokuda on 10/10/26.
//

import XCTest
@testable import Catodoro

@MainActor
final class RoutineSelectionTests: XCTestCase {
    func test_allSelectionSheetsUseInjectedAccentAfterDraftChanges() {
        let presenter = UIViewController()
        let accent = ColorOptions.neonPink.color

        for selection in [RoutineSelection.focus, .catnap, .sessions] {
            let editor = presenter.routineSelectionTestHooks.makeRoutineSelectionEditor(selection, configuration: .standard,
                                                              accent: accent) { _ in }
            editor.loadViewIfNeeded()
            let sheet = editor as! RoutineSelectionViewController
            XCTAssertEqual(sheet.selectionView.tintColor, accent)
            XCTAssertEqual(sheet.confirmButton.configuration?.baseBackgroundColor, accent)

            if selection != .sessions {
                // Regression: the preset chip selected on first render must already use the accent,
                // not the default system blue it had before `applyAccent` ran.
                let initiallySelected = selectedButtons(in: sheet.view)
                XCTAssertEqual(initiallySelected.count, 1, "\(selection) should open with one preset selected")
                initiallySelected.forEach { XCTAssertEqual($0.configuration?.baseBackgroundColor, accent) }
            }

            if let duration = editor as? DurationSelectionViewController {
                duration.testHooks.selectShortcut(minutes: 5)
                if selection == .focus {
                    duration.testHooks.selectShortcut(minutes: 25)
                }
            }

            func descendants(_ view: UIView) -> [UIView] {
                view.subviews.flatMap { [$0] + descendants($0) }
            }

            if selection == .sessions {
                XCTAssertTrue(descendants(sheet.view).contains {
                    $0.backgroundColor == accent.withAlphaComponent(0.18)
                }, "The session-count card should use the selected accent tint")
            }

            for button in descendants(sheet.view).compactMap({ $0 as? UIButton }) {
                if button.isSelected || ["Fewer sessions", "More sessions"].contains(button.accessibilityLabel ?? "") {
                    XCTAssertEqual(button.configuration?.baseBackgroundColor, accent)
                }
            }
        }
    }

    func test_durationSheetsPaintInitiallySelectedPresetWithAccentBeforeAnyInteraction() {
        let presenter = UIViewController()
        let accent = ColorOptions.neonPink.color

        // `.standard` opens on 25 min focus / 5 min break, which both match a preset chip.
        for (selection, expectedMinutes) in [(RoutineSelection.focus, 25), (.catnap, 5)] {
            let editor = presenter.routineSelectionTestHooks.makeRoutineSelectionEditor(selection, configuration: .standard,
                                                              accent: accent) { _ in }
                as! DurationSelectionViewController
            editor.loadViewIfNeeded()

            XCTAssertEqual(editor.selectedShortcut, expectedMinutes)
            let selected = selectedButtons(in: editor.view)
            XCTAssertEqual(selected.count, 1)
            XCTAssertEqual(selected.first?.configuration?.baseBackgroundColor, accent,
                           "\(selection) preset chip should use the injected accent on first render")
            XCTAssertNotEqual(selected.first?.configuration?.baseBackgroundColor, UIView().tintColor,
                              "\(selection) preset chip must not fall back to the default system tint")
            XCTAssertEqual(selected.first?.configuration?.baseForegroundColor, CatTheme.onAccent)
        }
    }

    func test_durationShortcutsRepaintWhenAccentChangesAfterConfigure() {
        let view = DurationSelectionView(mode: .focus, shortcuts: [15, 25, 50])
        view.configure(isValid: true, selectedShortcut: 25)

        for accent in [ColorOptions.neonPink.color, UIColor.systemGreen] {
            view.applyAccent(accent)

            let buttons = shortcutButtons(in: view)
            XCTAssertEqual(buttons.count, 3)

            for button in buttons {
                if button.isSelected {
                    XCTAssertEqual(button.configuration?.baseBackgroundColor, accent)
                    XCTAssertEqual(button.configuration?.baseForegroundColor, CatTheme.onAccent)
                } else {
                    XCTAssertNotEqual(button.configuration?.baseBackgroundColor, accent)
                    XCTAssertEqual(button.configuration?.baseForegroundColor, CatTheme.text)
                }
            }
        }

        XCTAssertEqual(view.selectedShortcut, 25, "Repainting must not change which preset is selected")
    }

    func test_durationShortcutSelectionMovesAccentToNewPreset() {
        let accent = ColorOptions.neonPink.color
        let view = DurationSelectionView(mode: .catnap, shortcuts: [0, 5, 10])
        view.applyAccent(accent)
        view.configure(isValid: true, selectedShortcut: 5)
        view.configure(isValid: true, selectedShortcut: 10)

        let selected = selectedButtons(in: view)
        XCTAssertEqual(selected.count, 1)
        XCTAssertEqual(view.selectedShortcut, 10)
        XCTAssertEqual(selected.first?.configuration?.baseBackgroundColor, accent)
        XCTAssertTrue(shortcutButtons(in: view).filter { !$0.isSelected }
            .allSatisfy { $0.configuration?.baseBackgroundColor != accent })

        view.configure(isValid: true, selectedShortcut: nil)
        XCTAssertTrue(selectedButtons(in: view).isEmpty)
        XCTAssertNil(view.selectedShortcut)
    }

    func test_summaryIncludesOnlyBreaksBetweenSessionsAndKeepsSeconds() {
        var routine = TimerConfigModel.standard
        XCTAssertEqual(routine.totalDuration, 6900)
        XCTAssertEqual(TimerConfigModel.durationSummary(routine.totalDuration), "1 hr 55 min")

        routine.intervals = 1
        XCTAssertEqual(routine.breakSubtotal, 0)
        XCTAssertEqual(routine.totalDuration, 1500)

        routine.intervals = 20
        routine.interval = .init(hours: 0, minutes: 0, seconds: 0)
        XCTAssertEqual(routine.totalDuration, 30000)
        XCTAssertEqual(TimerConfigModel.durationSummary(3661), "1 hr 1 min 1 sec")
    }

    func test_validationCoversAllFieldsAndSessionBounds() {
        var routine = TimerConfigModel.standard
        XCTAssertTrue(routine.isValid)

        for count in [0, 21] {
            routine.intervals = count
            XCTAssertFalse(routine.isValid)
        }

        routine.intervals = 20
        routine.mainTimer = .init(hours: 0, minutes: 0, seconds: 0)
        XCTAssertFalse(routine.isValid)
        routine.mainTimer = .init(hours: 23, minutes: 59, seconds: 59)
        XCTAssertTrue(routine.isValid)

        for timer in [TimerModel(hours: -1, minutes: 0, seconds: 0),
                      TimerModel(hours: 24, minutes: 0, seconds: 0),
                      TimerModel(hours: 0, minutes: 60, seconds: 0),
                      TimerModel(hours: 0, minutes: 0, seconds: 60)] {
            routine.interval = timer
            XCTAssertFalse(routine.isValid)
        }

        routine.interval = .init(hours: 23, minutes: 59, seconds: 59)
        XCTAssertEqual(TimerConfigModel.durationSummary(routine.totalDuration), "935 hr 59 min 21 sec")

        routine.intervals = 21
        let viewModel = TimerConfigViewModel(timerModel: routine, coreDataManager: nil)
        XCTAssertFalse(viewModel.isValidSelection)
    }

    func test_durationDraftDoesNotCommitAndReopeningRestoresConfirmedTime() {
        let host = UIViewController()
        var routine = TimerConfigModel.standard
        let editor = host.routineSelectionTestHooks.makeRoutineSelectionEditor(.focus, configuration: routine) { routine = $0 }
            as! DurationSelectionViewController
        editor.loadViewIfNeeded()
        editor.testHooks.selectShortcut(minutes: 50)
        XCTAssertEqual(routine.mainTimer.duration, 1500)

        // Discarding the editor (close or swipe) has no model mutation.
        let reopened = host.routineSelectionTestHooks.makeRoutineSelectionEditor(.focus, configuration: routine) { routine = $0 }
            as! DurationSelectionViewController
        reopened.loadViewIfNeeded()
        XCTAssertEqual(reopened.draft.duration, 1500)
        XCTAssertEqual(reopened.selectedMinutes, 25)

        reopened.testHooks.updateDraft(.init(hours: 1, minutes: 2, seconds: 3))
        reopened.testHooks.confirm()
        XCTAssertEqual(routine.mainTimer.duration, 3723)
        XCTAssertEqual(routine.interval.duration, 300)
        XCTAssertEqual(routine.intervals, 4)
    }

    func test_shortcutsResetSecondsAndConfirmationCommitsOnce() {
        let editor = DurationSelectionViewController(mode: .focus,
            duration: .init(hours: 1, minutes: 2, seconds: 3))
        editor.loadViewIfNeeded()
        var commits = 0
        editor.onCommit = { timer in
            commits += 1
            XCTAssertEqual(timer.duration, 900)
        }
        editor.testHooks.selectShortcut(minutes: 15)
        XCTAssertEqual(editor.selectedMinutes, 15)
        XCTAssertEqual(editor.draft.hours, 0)
        XCTAssertEqual(editor.draft.seconds, 0)
        editor.testHooks.confirm()
        editor.testHooks.confirm()
        XCTAssertEqual(commits, 1)
    }

    func test_shortcutSelectionTracksExactDraftIncludingSeconds() {
        let editor = DurationSelectionViewController(mode: .focus,
            duration: .init(hours: 0, minutes: 25, seconds: 0))
        editor.loadViewIfNeeded()
        XCTAssertEqual(editor.selectedShortcut, 25)

        editor.testHooks.selectShortcut(minutes: 15)
        XCTAssertEqual(editor.selectedShortcut, 15)

        editor.testHooks.updateDraft(.init(hours: 0, minutes: 15, seconds: 1))
        XCTAssertNil(editor.selectedShortcut)
    }

    func test_zeroFocusIsBlockedButZeroBreakCanBeConfirmed() {
        let zero = TimerModel(hours: 0, minutes: 0, seconds: 0)
        let focus = DurationSelectionViewController(mode: .focus, duration: zero)
        focus.loadViewIfNeeded()
        focus.onCommit = { _ in XCTFail("Zero focus should not commit") }
        XCTAssertFalse(focus.confirmButton.isEnabled)
        focus.testHooks.confirm()

        let catnap = DurationSelectionViewController(mode: .catnap, duration: zero)
        catnap.loadViewIfNeeded()
        var committed = false
        catnap.onCommit = { _ in committed = true }
        XCTAssertTrue(catnap.confirmButton.isEnabled)
        catnap.testHooks.confirm()
        XCTAssertTrue(committed)
    }

    func test_sessionsClampDraftAndCommitWithoutChangingOtherFields() {
        let host = AddPresetViewController(preferences: nil, viewModel: PresetEditorViewModel(coreDataManager: InMemoryPresetStore()))
        var routine = TimerConfigModel.standard
        let editor = host.routineSelectionTestHooks.makeRoutineSelectionEditor(.sessions, configuration: routine) { routine = $0 }
            as! SessionSelectionViewController
        editor.loadViewIfNeeded()
        XCTAssertEqual(editor.focusSummary, "25 min × 4")
        XCTAssertEqual(editor.breakSummary, "5 min × 3")
        XCTAssertEqual(editor.totalSummary, "1 hr 55 min")
        editor.testHooks.adjustCount(by: -20)
        XCTAssertEqual(editor.draftCount, 1)
        XCTAssertFalse(editor.canDecrease)
        XCTAssertEqual(routine.intervals, 4)
        XCTAssertEqual(editor.breakSummary, "No breaks")

        editor.testHooks.adjustCount(by: 20)
        XCTAssertEqual(editor.draftCount, 20)
        XCTAssertFalse(editor.canIncrease)
        editor.testHooks.confirm()
        XCTAssertEqual(routine.intervals, 20)
        XCTAssertEqual(routine.mainTimer.duration, 1500)
        XCTAssertEqual(routine.interval.duration, 300)
    }

    func test_presentingAnotherScreenDoesNotFinishSetup() {
        let controller = BaseViewController()
        var didFinish = false
        controller.onFinish = { didFinish = true }
        controller.beginAppearanceTransition(false, animated: false)
        controller.endAppearanceTransition()
        XCTAssertFalse(didFinish)
    }

    func test_invalidRoutineCannotBeSaved() async {
        let viewModel = TimerConfigViewModel(timerModel: .init(), coreDataManager: nil)

        do {
            try await viewModel.addPreset()
            XCTFail("An invalid routine must not be saved")
        } catch {
            XCTAssertTrue(error is TimerConfigViewModel.ValidationError)
        }
    }

    func test_durationViewModelValidatesDraftAndCommitsOnce() {
        let viewModel = DurationSelectionViewModel(mode: .focus,
            duration: .init(hours: 1, minutes: 2, seconds: 3))
        XCTAssertEqual(viewModel.shortcutMinutes, [15, 25, 50])
        XCTAssertNil(viewModel.selectedShortcut)
        XCTAssertFalse(viewModel.selectShortcut(minutes: 60))
        XCTAssertEqual(viewModel.draft.duration, 3723)

        viewModel.updateDraft(.init(hours: 0, minutes: 0, seconds: 0))
        XCTAssertFalse(viewModel.isValidSelection)
        XCTAssertNil(viewModel.confirm())

        XCTAssertTrue(viewModel.selectShortcut(minutes: 25))
        XCTAssertEqual(viewModel.selectedShortcut, 25)
        XCTAssertEqual(viewModel.confirm()?.duration, 1500)
        XCTAssertNil(viewModel.confirm())
    }

    func test_breakViewModelAllowsZeroAndRequiresExactShortcutMatch() {
        let viewModel = DurationSelectionViewModel(mode: .catnap,
            duration: .init(hours: 0, minutes: 5, seconds: 1))
        XCTAssertEqual(viewModel.shortcutMinutes, [0, 5, 10])
        XCTAssertNil(viewModel.selectedShortcut)
        XCTAssertFalse(viewModel.selectShortcut(minutes: 25))
        XCTAssertTrue(viewModel.selectShortcut(minutes: 0))
        XCTAssertTrue(viewModel.isValidSelection)
        XCTAssertEqual(viewModel.selectedShortcut, 0)
        XCTAssertEqual(viewModel.confirm()?.duration, 0)
    }

    func test_durationPickerDoesNotRetainItself() {
        weak var releasedPicker: TimerPickerView?

        autoreleasepool {
            let picker = TimerPickerView()
            releasedPicker = picker
        }

        XCTAssertNil(releasedPicker)
    }

    private func descendants(_ view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants($0) }
    }

    private func selectedButtons(in view: UIView) -> [UIButton] {
        descendants(view).compactMap { $0 as? UIButton }.filter(\.isSelected)
    }

    /// Preset chips live in the only stack made up entirely of buttons (close/confirm are not in a stack).
    private func shortcutButtons(in view: UIView) -> [UIButton] {
        descendants(view).compactMap { $0 as? UIStackView }
            .first { !$0.arrangedSubviews.isEmpty && $0.arrangedSubviews.allSatisfy { $0 is UIButton } }?
            .arrangedSubviews.compactMap { $0 as? UIButton } ?? []
    }
}

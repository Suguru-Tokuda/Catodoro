//
//  TimerView.swift
//  Catodoro
//
//  Created by Suguru Tokuda on 11/10/24.
//

import CatodoroShared
import UIKit

private enum AnimationMode: Equatable {
    case running
    case resting
    case paused
    case stopped
}

final class TimerView: BaseView {
    private enum WheelMetrics {
        /// Visible ring diameter ÷ PNG width (2 × 266.4 / 640)
        static let visibleRatio: CGFloat = 0.8325
        /// Space between the wheel's outer edge and the inner edge of the timer stroke
        static let gap: CGFloat = -Spacing.space2
    }

    private enum CatMetrics {
        /// Inner rim radius ÷ wheel image width (217.6 / 640)
        static let wheelInnerRadiusRatio: CGFloat = 0.34
        /// Cat width as a fraction of the wheel view's width — tune by eye
        static let widthRatio: CGFloat = 0.38
        /// Cat frame height ÷ width (e.g. 1.0 for square frames)
        static let aspectRatio: CGFloat = 384.0 / 640.0
        /// Transparent space under the paws in the cat PNG, as a fraction of cat height
        static let footPaddingRatio: CGFloat = 80.0 / 384.0

        /// Distance from wheel center to the cat view's bottom edge, as a fraction of wheel width
        static var bottomOffsetRatio: CGFloat {
            wheelInnerRadiusRatio + widthRatio * aspectRatio * footPaddingRatio
        }
    }

    var onPlayPauseButtonTap: (() -> Void)?
    var onSkipBreakTap: (() -> Void)?
    var onStopButtonTap: (() -> Void)?
    var onDismissButtonTap: (() -> Void)?

    private var isComplete = false
    private let accent: UIColor
    private let timerCircleView: TimerCircleView
    private let spinningWheelView = SpinningWheelView()
    private let frameAnimationView = FrameAnimationView()
    private let ringContainer = UIView()
    private var previousTimerState: TimerPresentationState?

    private let scrollView: UIScrollView = {
        let view = UIScrollView()
        view.showsVerticalScrollIndicator = false

        return view
    }()

    private let stackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = Spacing.space16

        return stack
    }()

    private let timerNameLabel: UILabel = {
        let label = UILabel()
        label.font = CatTheme.font(.subheadline, weight: .semibold)
        label.textColor = CatTheme.secondaryText
        label.textAlignment = .center
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true

        return label
    }()

    private let sessionLabel: UILabel = {
        let label = UILabel()
        label.font = CatTheme.font(.title3, weight: .semibold)
        label.textColor = CatTheme.text
        label.textAlignment = .center
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true

        return label
    }()

    private let timerLabel: UILabel = {
        let label = UILabel()
        let font = UIFont.monospacedDigitSystemFont(ofSize: 56, weight: .bold)
        label.font = UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: font)
        label.textColor = CatTheme.text
        label.textAlignment = .center
        label.adjustsFontForContentSizeCategory = true
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.4
        label.accessibilityIdentifier = AccessibilityID.timerCountdown

        return label
    }()

    private let statusLabel: UILabel = {
        let label = UILabel()
        label.font = CatTheme.font(.subheadline)
        label.textColor = CatTheme.secondaryText
        label.textAlignment = .center
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true

        return label
    }()

    private let messageLabel: UILabel = {
        let label = UILabel()
        label.font = CatTheme.font(.subheadline)
        label.textColor = CatTheme.secondaryText
        label.textAlignment = .center
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true

        return label
    }()

    private let pawsStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = Spacing.space12
        stack.alignment = .center
        stack.isAccessibilityElement = true

        return stack
    }()

    private let pawIndicators: [UIImageView] = {
        (0..<6).map { _ in
            let image = UIImageView(image: UIImage(named: "CatPaw"))
            image.contentMode = .scaleAspectFit
            image.isAccessibilityElement = false
            image.widthAnchor.constraint(equalToConstant: Spacing.space28).isActive = true
            image.heightAnchor.constraint(equalToConstant: Spacing.space28).isActive = true

            return image
        }
    }()

    private let primaryButton: UIButton = {
        let button = UIButton(type: .system)
        var configuration = UIButton.Configuration.filled()
        configuration.baseForegroundColor = CatTheme.onAccent
        configuration.cornerStyle = .capsule
        configuration.imagePadding = Spacing.space10
        configuration.contentInsets = .init(top: Spacing.space16, leading: Spacing.space20, bottom: Spacing.space16, trailing: Spacing.space20)
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var updated = attributes
            updated.font = CatTheme.font(.headline, weight: .semibold)

            return updated
        }
        button.configuration = configuration

        return button
    }()

    private let skipBreakButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle(AppStrings.Common.skipBreak, for: .normal)
        button.titleLabel?.font = CatTheme.font(.body, weight: .semibold)
        button.isHidden = true
        button.accessibilityIdentifier = AccessibilityID.skipBreak
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()

    private let secondaryButton: UIButton = {
        let button = UIButton(type: .system)
        var configuration = UIButton.Configuration.bordered()
        configuration.baseForegroundColor = CatTheme.secondaryText
        configuration.baseBackgroundColor = .clear
        configuration.background.strokeColor = CatTheme.separator
        configuration.background.strokeWidth = 1
        configuration.cornerStyle = .capsule
        configuration.imagePadding = Spacing.space10
        configuration.contentInsets = .init(top: Spacing.space16, leading: Spacing.space20, bottom: Spacing.space16, trailing: Spacing.space20)
        button.configuration = configuration

        return button
    }()

    init(frame: CGRect, strokeColor: UIColor = ColorOptions.neonBlue.color) {
        self.accent = strokeColor
        self.timerCircleView = TimerCircleView(strokeColor: strokeColor)
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func constructSubviews() {
        super.constructSubviews()
        backgroundColor = CatTheme.background
        constructScrollContent()
        constructRingContent()
        constructControls()
        addActions()
    }

    private func constructScrollContent() {
        addAutolayoutSubview(scrollView)
        scrollView.addAutolayoutSubview(stackView)
        stackView.addArrangedSubviews([
            timerNameLabel,
            sessionLabel,
            ringContainer,
            pawsStack,
            messageLabel,
            primaryButton,
            skipBreakButton,
            secondaryButton
        ])
        stackView.setCustomSpacing(Spacing.space4, after: timerNameLabel)
        stackView.setCustomSpacing(Spacing.space28, after: messageLabel)
    }

    private func constructRingContent() {
        ringContainer.addAutolayoutSubviews([
            spinningWheelView,
            frameAnimationView,
            timerCircleView,
            timerLabel,
            statusLabel
        ])
    }

    private func constructControls() {
        pawsStack.addArrangedSubviews(pawIndicators)
        primaryButton.configuration?.baseBackgroundColor = accent

        skipBreakButton.tintColor = accent
        skipBreakButton.heightAnchor.constraint(greaterThanOrEqualToConstant: Spacing.space44).isActive = true
    }

    private func addActions() {
        primaryButton.addAction(UIAction { [weak self] _ in
            self?.onPlayPauseButtonTap?()
        }, for: .touchUpInside)

        skipBreakButton.addAction(UIAction { [weak self] _ in
            self?.onSkipBreakTap?()
        }, for: .touchUpInside)

        secondaryButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }

            if isComplete {
                onDismissButtonTap?()
            } else {
                onStopButtonTap?()
            }
        }, for: .touchUpInside)
    }

    override func constructSubviewLayoutConstraints() {
        super.constructSubviewLayoutConstraints()

        constructScrollViewConstraints()
        constructStackViewConstraints()
        constructRingContainerConstraints()
        constructSpinningWheelConstraints()
        constructCatConstraints()
        constructLabelsConstraints()
        constructButtonsConstraints()
    }

    private func constructScrollViewConstraints() {
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.contentLayoutGuide.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor)
        ])
    }

    private func constructStackViewConstraints() {
        let contentWidth = stackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -Spacing.space20 * 2)
        contentWidth.priority = .defaultHigh

        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: Spacing.space28),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Spacing.space28),
            contentWidth,
            stackView.widthAnchor.constraint(lessThanOrEqualToConstant: Spacing.space420)
        ])
    }

    private func constructRingContainerConstraints() {
        let ringWidth = ringContainer.widthAnchor.constraint(equalTo: stackView.widthAnchor)
        ringWidth.priority = .defaultHigh

        NSLayoutConstraint.activate([
            ringWidth,
            ringContainer.widthAnchor.constraint(lessThanOrEqualToConstant: Spacing.space340),
            ringContainer.heightAnchor.constraint(equalTo: ringContainer.widthAnchor),
            timerCircleView.leadingAnchor.constraint(equalTo: ringContainer.leadingAnchor),
            timerCircleView.trailingAnchor.constraint(equalTo: ringContainer.trailingAnchor),
            timerCircleView.topAnchor.constraint(equalTo: ringContainer.topAnchor),
            timerCircleView.bottomAnchor.constraint(equalTo: ringContainer.bottomAnchor)
        ])
    }

    private func constructSpinningWheelConstraints() {
        let strokeInset = timerCircleView.innerEdgeInset
        let m = 1 / WheelMetrics.visibleRatio

        NSLayoutConstraint.activate([
            spinningWheelView.centerXAnchor.constraint(equalTo: timerCircleView.centerXAnchor),
            spinningWheelView.centerYAnchor.constraint(equalTo: timerCircleView.centerYAnchor),
            // visibleWheel = circleWidth - 2 * strokeInset - 2 * gap
            spinningWheelView.widthAnchor.constraint(
                equalTo: timerCircleView.widthAnchor,
                multiplier: m,
                constant: -2 * (strokeInset + WheelMetrics.gap) * m
            ),
            spinningWheelView.heightAnchor.constraint(equalTo: spinningWheelView.widthAnchor)
        ])
    }

    private func constructCatConstraints() {
        let cat = frameAnimationView
        let wheel = spinningWheelView
        let footOffset = wheel.centerYAnchor
            .anchorWithOffset(to: cat.bottomAnchor)
            .constraint(equalTo: wheel.widthAnchor, multiplier: CatMetrics.bottomOffsetRatio)
        NSLayoutConstraint.activate([
            cat.centerXAnchor.constraint(equalTo: wheel.centerXAnchor),
            footOffset,
            cat.widthAnchor.constraint(equalTo: wheel.widthAnchor, multiplier: CatMetrics.widthRatio),
            cat.heightAnchor.constraint(equalTo: cat.widthAnchor, multiplier: CatMetrics.aspectRatio)
        ])
    }

    private func constructLabelsConstraints() {
        NSLayoutConstraint.activate([
            timerLabel.topAnchor.constraint(equalTo: ringContainer.topAnchor, constant: Spacing.space65),
            timerLabel.centerXAnchor.constraint(equalTo: ringContainer.centerXAnchor),
            timerLabel.widthAnchor.constraint(equalTo: ringContainer.widthAnchor, multiplier: 0.8),
            statusLabel.topAnchor.constraint(equalTo: timerLabel.bottomAnchor, constant: Spacing.space4),
            statusLabel.centerXAnchor.constraint(equalTo: ringContainer.centerXAnchor),
            statusLabel.widthAnchor.constraint(equalTo: ringContainer.widthAnchor, multiplier: 0.75),
            timerNameLabel.widthAnchor.constraint(equalTo: stackView.widthAnchor),
            sessionLabel.widthAnchor.constraint(equalTo: stackView.widthAnchor),
            messageLabel.widthAnchor.constraint(equalTo: stackView.widthAnchor)
        ])
    }

    private func constructButtonsConstraints() {
        NSLayoutConstraint.activate([
            primaryButton.widthAnchor.constraint(equalTo: stackView.widthAnchor),
            secondaryButton.widthAnchor.constraint(equalTo: stackView.widthAnchor),
            skipBreakButton.widthAnchor.constraint(equalTo: stackView.widthAnchor),
            primaryButton.heightAnchor.constraint(greaterThanOrEqualToConstant: Spacing.space56),
            secondaryButton.heightAnchor.constraint(greaterThanOrEqualToConstant: Spacing.space52),
            skipBreakButton.heightAnchor.constraint(greaterThanOrEqualToConstant: Spacing.space52),
        ])
    }

    func configure(_ state: TimerPresentationState) {
        isComplete = state.status == .finished
        configureLabels(state)
        configureButtons(state: state)
        configureCircleView(state: state)
        configureAnimationView(state: state)
        configurePawIndicators(state: state)

        previousTimerState = state
    }

    private func configureLabels(_ state: TimerPresentationState) {
        configureSessionLabels(state)
        configureCountdownLabel(state)
        configureStatusLabels(state)
    }

    private func configureSessionLabels(_ state: TimerPresentationState) {
        timerNameLabel.text = state.phaseTitle.uppercased()
        sessionLabel.text = state.sessionSummary
    }

    private func configureCountdownLabel(_ state: TimerPresentationState) {
        timerLabel.text = state.countdown
        timerLabel.accessibilityLabel = AppStrings.Common.timeRemaining
        timerLabel.accessibilityValue = TimerConfigModel.durationSummary(ceil(state.remainingDuration))
    }

    private func configureStatusLabels(_ state: TimerPresentationState) {
        statusLabel.text = isComplete ? AppStrings.Timer.wellDone : (state.status == .paused ? AppStrings.Common.paused : (state.isBreak ? AppStrings.Common.restYourPaws : AppStrings.Common.timeToFocus))
        messageLabel.text = isComplete ? AppStrings.Timer.onePawAtATimeYouDidIt
            : (state.status == .paused ? AppStrings.Timer.yourRoutineWillBeHereWhenYoureReady : AppStrings.Timer.yourCatIsKeepingYouCompany)
    }

    private func configureCircleView(
        state: TimerPresentationState
    ) {
        let previous = previousTimerState
        let shouldAnimate =
            state.status == .playing &&
            previous?.status == .playing &&
            previous?.isBreak == state.isBreak &&
            previous?.sessionIndex == state.sessionIndex &&
            previous?.phaseDuration == state.phaseDuration &&
            abs((previous?.remainingDuration ?? state.remainingDuration) - state.remainingDuration) < 0.5

        timerCircleView.configure(progress: isComplete ? 1 : 1 - state.progress, animated: shouldAnimate)
    }

    private func configureButtons(state: TimerPresentationState) {
        configurePrimaryButton(state: state)
        configureSecondaryButton()
        skipBreakButton.isHidden = !state.isBreak || isComplete
    }

    private func configurePrimaryButton(state: TimerPresentationState) {
        primaryButton.configuration?.title = isComplete ?
            AppStrings.Common.focusAgain : (state.status == .playing ? AppStrings.Common.pause : AppStrings.Common.resume)
        primaryButton.configuration?.image = UIImage(systemName: isComplete ? "arrow.clockwise" : (state.status == .playing ? "pause.fill" : "play.fill"))
    }

    private func configureSecondaryButton() {
        secondaryButton.configuration?.title = isComplete ? AppStrings.Timer.backToRoutine : AppStrings.Timer.endSession
        secondaryButton.configuration?.image = UIImage(systemName: isComplete ? "arrow.left" : "stop.fill")
    }

    private func configurePawIndicators(state: TimerPresentationState) {
        pawsStack.accessibilityLabel = state.sessionSummary

        for (index, paw) in pawIndicators.enumerated() {
            paw.isHidden = index >= min(6, state.sessionCount)
            paw.tintColor = isComplete || index < state.sessionIndex ? accent : CatTheme.disabled
        }
    }
}

// MARK: - Animation

extension TimerView {
    private func animationMode(for state: TimerPresentationState) -> AnimationMode {
        switch state.status {
        case .playing: return state.isBreak ? .resting : .running
        case .finished: return .stopped
        default: return .paused
        }
    }

    private func configureAnimationView(state: TimerPresentationState) {
        let newMode = animationMode(for: state)
        let oldMode = previousTimerState.map(animationMode(for:))
        guard oldMode != newMode else { return }

        applyAnimationMode(newMode)
    }

    private func frameAnimation(for mode: AnimationMode) -> FrameAnimation? {
        switch mode {
        case .running: return .catRun
        case .resting: return .catRest
        case .stopped: return .catDone
        case .paused:  return nil          // keep whatever is loaded, just freeze it
        }
    }

    private func applyAnimationMode(_ mode: AnimationMode) {
        if let animation = frameAnimation(for: mode) {
            frameAnimationView.configure(with: animation)
        }

        if UIAccessibility.isReduceMotionEnabled {
            spinningWheelView.stopAnimation()
            frameAnimationView.stopAnimation()
            return
        }

        switch mode {
        case .running:
            spinningWheelView.startAnimation()
            frameAnimationView.startAnimation()
        case .resting:
            spinningWheelView.pauseAnimation()
            frameAnimationView.startAnimation()
        case .paused:
            spinningWheelView.pauseAnimation()
            frameAnimationView.pauseAnimation()
        case .stopped:
            frameAnimationView.startAnimation()
            spinningWheelView.stopAnimation()
        }
    }
}

extension FrameAnimation {
    static let catRun = FrameAnimation(namePrefix: "cat-run-", frameCount: 8, fps: 8)
    static let catRest = FrameAnimation(namePrefix: "resting-cat-", frameCount: 120, fps: 30)
    static let catDone = FrameAnimation(namePrefix: "cat-done-", frameCount: 8, fps: 6)
}

#if DEBUG
extension TimerView {
    var testHooks: TestHooks {
        .init(target: self)
    }

    struct TestHooks {
        let target: TimerView

        var catAnimation: FrameAnimation? {
            target.frameAnimationView.animation
        }

        var spinningWheelView: SpinningWheelView {
            target.spinningWheelView
        }


        var timerNameLabel: UILabel {
            target.timerNameLabel
        }

        var timerLabel: UILabel {
            target.timerLabel
        }

        var timerCircleView: TimerCircleView {
            target.timerCircleView
        }

        var primaryButton: UIButton {
            target.primaryButton
        }

        var skipBreakButton: UIButton {
            target.skipBreakButton
        }

        var secondaryButton: UIButton {
            target.secondaryButton
        }

        var statusLabel: UILabel {
            target.statusLabel
        }
    }
}
#endif

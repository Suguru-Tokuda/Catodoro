//
//  FrameAnimationView.swift
//  Catodoro
//
//  Created by Suguru Tokuda on 12/4/26.
//

import UIKit

struct FrameAnimation: Equatable {
    let namePrefix: String
    let frameCount: Int
    let fps: Double
    var firstIndex: Int = 1
    var digits: Int = 3
    var repeatCount: Int = 0

    var frameNames: [String] {
        (firstIndex..<firstIndex + frameCount).map {
            namePrefix + String(format: "%0\(digits)d", $0)
        }
    }
}

protocol TimerAnimating: AnyObject {
    func startAnimation()
    func pauseAnimation()
    func stopAnimation()
    func setSpeed(_ multiplier: Double)
}

final class FrameAnimationView: UIImageView, TimerAnimating {
    private(set) var animation: FrameAnimation?
    private var currentSpeed: Float = 1

    /// Sized entirely by constraints; the frame images' pixel size must not affect layout.
    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
    }

    func configure(with animation: FrameAnimation) {
        guard self.animation != animation else { return }
        stopAnimation()
        self.animation = animation
        let frames = animation.frameNames.compactMap { UIImage(named: $0) }
        assert(frames.count == animation.frameCount, "Missing frames for \(animation.namePrefix)")

        animationImages = frames
        animationDuration = Double(frames.count) / animation.fps
        animationRepeatCount = animation.repeatCount
        image = frames.first
        contentMode = .scaleAspectFit
    }

    func startAnimation() {
        if !isAnimating { startAnimating() }
        resumeLayer()
    }

    func pauseAnimation() {
        guard layer.speed != 0 else { return }
        let pausedTime = layer.convertTime(CACurrentMediaTime(), from: nil)
        layer.speed = 0
        layer.timeOffset = pausedTime
    }

    func setSpeed(_ multiplier: Double) {
        let wasPaused = layer.speed == 0
        layer.timeOffset = layer.convertTime(CACurrentMediaTime(), from: nil)
        layer.beginTime = CACurrentMediaTime()
        currentSpeed = Float(multiplier)
        layer.speed = wasPaused ? 0 : currentSpeed
    }

    func stopAnimation() {
        stopAnimating()
        layer.speed = 1
        layer.timeOffset = 0
        layer.beginTime = 0
    }

    // MARK: - Helper

    private func resumeLayer() {
        guard layer.speed == 0 else { return }
        let pausedTime = layer.timeOffset
        layer.speed = currentSpeed
        layer.timeOffset = 0
        layer.beginTime = 0
        layer.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) - pausedTime
    }
}

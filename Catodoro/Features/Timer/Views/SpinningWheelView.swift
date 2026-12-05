//
//  SpinningWheelView.swift
//  Catodoro
//
//  Created by Suguru Tokuda on 12/4/26.
//

import UIKit

final class SpinningWheelView: BaseView, TimerAnimating {

    private let imageView: UIImageView = {
        let imageView = UIImageView(image: UIImage(named: "wheel-spin-001"))
        imageView.contentMode = .scaleAspectFit
        // The 640 pt image must never push the layout; the wheel's size comes from TimerView's constraints.
        for axis in [NSLayoutConstraint.Axis.horizontal, .vertical] {
            imageView.setContentCompressionResistancePriority(.defaultLow, for: axis)
            imageView.setContentHuggingPriority(.defaultLow, for: axis)
        }
        return imageView
    }()
    private let animationKey = "wheelSpin"

    var baseDuration: CFTimeInterval = 2.5
    private var currentSpeed: Float = 1

    override func constructSubviews() {
        super.constructSubviews()
        addAutolayoutSubview(imageView)
    }

    override func constructSubviewLayoutConstraints() {
        super.constructSubviewLayoutConstraints()
        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    // MARK: - TimerAnimating

    func startAnimation() {
        let layer = imageView.layer
        if layer.animation(forKey: animationKey) == nil {
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.fromValue = 0
            spin.toValue = CGFloat.pi * 2
            spin.duration = baseDuration
            spin.repeatCount = .infinity
            spin.isRemovedOnCompletion = false
            layer.add(spin, forKey: animationKey)
        }
        resume()
    }

    func pauseAnimation() {
        let layer = imageView.layer
        guard layer.speed != 0 else { return }
        let pausedTime = layer.convertTime(CACurrentMediaTime(), from: nil)
        layer.speed = 0
        layer.timeOffset = pausedTime
    }

    func stopAnimation() {
        imageView.layer.removeAnimation(forKey: animationKey)
        imageView.layer.speed = 1
        imageView.layer.timeOffset = 0
        imageView.layer.beginTime = 0
    }

    func setSpeed(_ multiplier: Double) {
        let layer = imageView.layer
        let wasPaused = layer.speed == 0
        let now = layer.convertTime(CACurrentMediaTime(), from: nil)
        layer.timeOffset = now
        layer.beginTime = CACurrentMediaTime()
        layer.speed = wasPaused ? 0 : Float(multiplier)
        currentSpeed = Float(multiplier)
    }

    // MARK: - Helper functions

    private func resume() {
        let layer = imageView.layer
        guard layer.speed == 0 else { return }

        let pausedTime = layer.timeOffset
        layer.speed = currentSpeed
        layer.timeOffset = 0
        layer.beginTime = 0
        let sincePause = layer.convertTime(CACurrentMediaTime(), from: nil)
        layer.beginTime = sincePause - pausedTime
    }
}

#if DEBUG
extension SpinningWheelView {
    var testHooks: TestHooks {
        .init(target: self)
    }

    struct TestHooks {
        let target: SpinningWheelView

        var imageView: UIImageView {
            target.imageView
        }

        var animationKey: String {
            target.animationKey
        }
    }
}
#endif

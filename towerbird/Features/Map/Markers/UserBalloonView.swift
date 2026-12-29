import MapLibre
import UIKit

final class UserBalloonAnnotation: MLNPointAnnotation {}

final class UserBalloonView: MLNAnnotationView {
    static let reuseID = "user-balloon"

    var avatar: UIImage? {
        get { balloon.avatar }
        set { balloon.avatar = newValue }
    }

    private let balloon = UserBalloon()

    static func make() -> UserBalloonView {
        let view = UserBalloonView(reuseIdentifier: reuseID)
        view.frame = CGRect(origin: .zero, size: UserBalloon.size)
        view.centerOffset = CGVector(dx: 0, dy: UserBalloon.centerLift)
        view.isEnabled = false
        view.isUserInteractionEnabled = false
        view.scalesWithViewingDistance = false
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        view.addSubview(view.balloon)
        return view
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { balloon.popIn() }
    }
}

final class UserBalloon: UIView {
    static let avatarDiameter: CGFloat = 38

    private static let border: CGFloat = 3
    private static let tail = CGSize(width: 14, height: 8)
    private static let dotClearance: CGFloat = 13
    private static let diameter = avatarDiameter + border * 2
    static let size = CGSize(width: diameter, height: diameter + tail.height)
    static let centerLift = -(size.height / 2 + dotClearance)

    var avatar: UIImage? {
        didSet { showAvatar() }
    }

    private let bubble = UIView()
    private let imageView = UIImageView()
    private let tailLayer = CAShapeLayer()

    init() {
        super.init(frame: CGRect(origin: .zero, size: Self.size))
        isUserInteractionEnabled = false
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 2)

        tailLayer.path = Self.tailPath(width: Self.diameter).cgPath
        tailLayer.fillColor = UIColor.white.cgColor
        layer.addSublayer(tailLayer)

        bubble.frame = CGRect(x: 0, y: 0, width: Self.diameter, height: Self.diameter)
        bubble.backgroundColor = .white
        bubble.layer.cornerRadius = Self.diameter / 2
        addSubview(bubble)

        imageView.frame = bubble.bounds.insetBy(dx: Self.border, dy: Self.border)
        imageView.layer.cornerRadius = Self.avatarDiameter / 2
        imageView.clipsToBounds = true
        bubble.addSubview(imageView)
        showAvatar()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // The map owns the anchor point, so this moves the view to grow from its tip
    func popIn() {
        let scale: CGFloat = 0.2
        transform = CGAffineTransform(translationX: 0, y: bounds.height * (1 - scale) / 2).scaledBy(x: scale, y: scale)
        UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0) {
            self.transform = .identity
        }
    }

    private func showAvatar() {
        if let avatar {
            imageView.image = avatar
            imageView.contentMode = .scaleAspectFill
            imageView.backgroundColor = .clear
        } else {
            imageView.image = UIImage(systemName: "person.fill")
            imageView.contentMode = .center
            imageView.tintColor = .white
            imageView.backgroundColor = .systemGray3
            imageView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: Self.avatarDiameter * 0.45, weight: .medium)
        }
    }

    private static func tailPath(width: CGFloat) -> UIBezierPath {
        let path = UIBezierPath()
        let top = width - 2
        path.move(to: CGPoint(x: width / 2 - tail.width / 2, y: top))
        path.addLine(to: CGPoint(x: width / 2 + tail.width / 2, y: top))
        path.addLine(to: CGPoint(x: width / 2, y: width + tail.height))
        path.close()
        return path
    }
}

import UIKit

// The first keyboard is slow to load, so it's loaded at launch
@MainActor
enum KeyboardWarmup {
    private static let firstFrameDelay: Duration = .milliseconds(350)
    private static var isStarted = false

    static func start() {
        guard !isStarted else { return }
        isStarted = true
        Task {
            try? await Task.sleep(for: firstFrameDelay)
            if !warmUp() { isStarted = false }
        }
    }

    private static func warmUp() -> Bool {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return false }
        let field = UITextField(frame: CGRect(x: -200, y: -200, width: 10, height: 10))
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.isAccessibilityElement = false
        window.addSubview(field)
        UIView.performWithoutAnimation {
            field.becomeFirstResponder()
            field.resignFirstResponder()
        }
        field.removeFromSuperview()
        return true
    }
}

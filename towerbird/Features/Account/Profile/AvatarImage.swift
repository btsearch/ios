import SwiftUI
import UIKit

enum AvatarImage {
    static func image(for me: Me, diameter: CGFloat, scale: CGFloat, pipeline: ImagePipeline) async -> UIImage {
        var photo: UIImage?
        if let url = me.avatarURL {
            photo = await pipeline.image(for: .photo(url, maxPixelSize: diameter * scale))
        }
        return render(photo: photo, initial: AvatarPlaceholder.initial(of: UserIdentity(me).avatarName), diameter: diameter, scale: scale)
    }

    private static func render(photo: UIImage?, initial: String, diameter: CGFloat, scale: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        let bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        let image = UIGraphicsImageRenderer(bounds: bounds, format: format).image { _ in
            UIBezierPath(ovalIn: bounds).addClip()
            if let photo, photo.size.width > 0, photo.size.height > 0 {
                let fill = max(diameter / photo.size.width, diameter / photo.size.height)
                let size = CGSize(width: photo.size.width * fill, height: photo.size.height * fill)
                photo.draw(in: CGRect(x: (diameter - size.width) / 2, y: (diameter - size.height) / 2, width: size.width, height: size.height))
            } else {
                UIColor(AvatarPlaceholder.color).setFill()
                UIRectFill(bounds)
                let base = UIFont.systemFont(ofSize: diameter * 0.46, weight: .semibold)
                let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 0) } ?? base
                let text = NSAttributedString(string: initial, attributes: [.font: font, .foregroundColor: UIColor.white])
                let size = text.size()
                text.draw(at: CGPoint(x: (diameter - size.width) / 2, y: (diameter - size.height) / 2))
            }
        }
        return image.withRenderingMode(.alwaysOriginal)
    }
}

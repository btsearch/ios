import SwiftUI

struct PageColumns: Equatable {
    let list: CGFloat
    let fold: CGFloat

    static let narrowestPage: CGFloat = 340

    init(width: CGFloat, fold: CGRect?) {
        if let fold, fold.height > fold.width {
            list = fold.minX
            self.fold = fold.width
        } else {
            list = switch width {
            case 1000...: 380
            case 900...: 340
            default: min(320, width - 380)
            }
            self.fold = 0
        }
    }
}

extension WindowLayoutKeeper {
    var columns: PageColumns { PageColumns(width: width, fold: fold) }
}

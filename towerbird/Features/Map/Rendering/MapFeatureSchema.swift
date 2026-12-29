enum FeatureKey {
    static let id = "id"
    static let image = "i"
    static let selectedImage = "is"
    static let color = "c"
    static let ring = "r"
    static let kind = "k"
    static let expired = "x"
    static let omni = "s"
    static let label = "l"
    static let halfRows = "h"
}

enum AzimuthKind {
    static let fill = 0
    static let outline = 1
    static let wedge = 3
}

enum LinkKind {
    static let line = 0
    static let endpoint = 1
}

enum MeasureKind {
    static let line = 0
    static let circle = 1
}

import SwiftUI

enum SharingLinks {
    private static let ranSharingArticles: [String: String] = [
        "PL": "https://biuroprasowe.orange.pl/blog/gdy-dwoch-operatorow-korzysta-z-jednej-anteny-i-nie-tylko/",
    ]
    static let mocn = URL(string: "https://www.vodafonethree.com/merger-sharing-mobile-networks-everything-you-need-to-know-mocn/")

    static func ranSharing(countryCode: String?) -> URL? {
        countryCode.flatMap { ranSharingArticles[$0] }.flatMap(URL.init(string:))
    }

    static func linking(_ term: String, in text: String, to url: URL?) -> AttributedString {
        var result = AttributedString(text)
        if let url, let range = result.range(of: term, options: .backwards) {
            result[range].link = url
        }
        return result
    }
}

extension View {
    func sharingCardLayout() -> some View {
        padding(16).frame(width: 300, alignment: .leading)
    }
}

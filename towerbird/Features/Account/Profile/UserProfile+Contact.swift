import Foundation

extension UserProfile {
    func hidesContact(signedIn: Bool) -> Bool {
        isContactHidden == true && !signedIn
    }

    var shownContact: Contact? {
        guard let contact, !contact.isEmpty else { return nil }
        return contact
    }
}

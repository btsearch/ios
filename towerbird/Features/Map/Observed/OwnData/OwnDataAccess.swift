struct OwnDataAccess {
    let observationsOn: Bool
    let isSignedIn: Bool
    let holdsScope: Bool
    var isRefused = false
    let signIn: SignInScopes

    var isOffered: Bool { isSignedIn && holdsScope }
    var isAvailable: Bool { isOffered && !isRefused }
    var asksToSignInAgain: Bool { observationsOn && isSignedIn && !holdsScope && signIn.asks(for: .observations) }
}

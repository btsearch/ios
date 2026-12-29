@testable import towerbird

extension AuthManager {
    convenience init(tokens: TokenStore, server: Server) {
        self.init(tokens: tokens, api: APIClient(tokens: tokens, server: server), server: server)
    }
}

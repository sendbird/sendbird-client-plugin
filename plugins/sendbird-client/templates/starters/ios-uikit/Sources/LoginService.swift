import Foundation

/// The app's own sign-in. Sendbird connects here after your sign-in succeeds, with that user ID
/// and, when given, the test user's token; in production the token comes from your server.
/// Sendbird disconnects in onLogout.
final class LoginService {
    func onLoginSucceeded(userId: String, token: String? = nil) {
        // Sendbird connect goes here.
        _ = userId
        _ = token
    }

    func onLogout() {
        // Sendbird disconnect goes here.
    }
}

import Foundation

/// The app's own sign-in calls these. Sendbird connects after `onLoginSucceeded` and disconnects in
/// `onLogout`. Any instance works: both forward to the one app-wide session (BP16), so a sign-in
/// from the sign-in screen, a deep link, or a test reaches the same place.
final class LoginService {
    /// token: only the sample sign-in screen passes one (a test user's token). Your own sign-in calls
    /// `onLoginSucceeded(userId:)`, and the token then comes from your server (TokenProvider).
    func onLoginSucceeded(userId: String, token: String? = nil) {
        Task { @MainActor in SendbirdSession.shared.signIn(userId: userId, typedToken: token) }
    }

    func onLogout() {
        Task { @MainActor in SendbirdSession.shared.signOut() }
    }
}

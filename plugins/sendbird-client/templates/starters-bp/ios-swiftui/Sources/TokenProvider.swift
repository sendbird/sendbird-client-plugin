// source: https://sendbird.com/docs/chat/sdk/v4/ios/application/authenticating-a-user/authentication
import Foundation

enum TokenProvider {
    /// BP03 / BP04: the one place that asks your server for a Sendbird session token. Before production,
    /// replace the body with a call to your server, which checks who the user is and issues the token
    /// with its API token; the app never holds the API token. Cache the token on the device instead of
    /// issuing a new one on every sign-in. Until then it returns no token: sign in with a test user's
    /// token typed on the sign-in screen. Connecting with a user ID alone works only on an application
    /// that allows it; never allow that in production, where anyone with the App ID could sign in as
    /// any user. Tokens are secrets: never hard-code, log, or commit them.
    static func fetchSessionToken(userId: String, completion: @escaping (String?) -> Void) {
        _ = userId
        completion(nil)
    }
}

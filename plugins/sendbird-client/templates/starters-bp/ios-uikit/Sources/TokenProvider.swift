// source: https://sendbird.com/docs/chat/sdk/v4/ios/application/authenticating-a-user/authentication
import Foundation

enum TokenProvider {
    /// BP03 / BP04: the one place that asks your server for a Sendbird session token. It returns no
    /// token, which works only with an application that allows connecting with a user ID alone.
    /// Use that only on a test app, never in production: anyone with the App ID could sign in as any user.
    /// Replace the body with a call to your server, and cache the token on the device instead of
    /// issuing a new one on every sign-in. Tokens are secrets: never hard-code, log, or commit them.
    static func fetchSessionToken(userId: String, completion: @escaping (String?) -> Void) {
        _ = userId
        completion(nil)
    }
}

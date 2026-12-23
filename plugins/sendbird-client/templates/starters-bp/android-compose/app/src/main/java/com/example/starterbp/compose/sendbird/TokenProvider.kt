// source: https://sendbird.com/docs/chat/sdk/v4/android/application/authenticating-a-user/authentication
package com.example.starterbp.compose.sendbird

/**
 * BP03 / BP04: the one place that asks your server for a Sendbird session token. Before production,
 * replace the body with a call to your server, which checks who the user is and issues the token
 * with its API token; the app never holds the API token. Until then it returns no token: sign in
 * with a test user's token typed on the sign-in screen. Connecting with a user ID alone works only on
 * an application that allows it; never allow that in production, where anyone with the App ID could
 * sign in as any user. Tokens are secrets: never hard-code, log, or commit them.
 */
object TokenProvider {
    fun fetchSessionToken(userId: String, callback: (String?) -> Unit) {
        callback(null)
    }
}

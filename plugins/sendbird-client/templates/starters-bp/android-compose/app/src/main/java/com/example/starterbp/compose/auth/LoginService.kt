package com.example.starterbp.compose.auth

import com.example.starterbp.compose.sendbird.SendbirdSession

/**
 * The app's own sign-in calls these. Sendbird connects after [onLoginSucceeded] and disconnects in
 * [onLogout]. Any instance works: both forward to the one app-wide session (BP16), so a sign-in
 * from the sign-in screen, a deep link, or a test reaches the same place. Call on the main thread.
 */
class LoginService {
    // token: only the sample sign-in screen passes one (a test user's token). Your own sign-in calls
    // onLoginSucceeded(userId), and the token then comes from your server (sendbird/TokenProvider.kt).
    fun onLoginSucceeded(userId: String, token: String? = null) {
        SendbirdSession.signIn(userId, token)
    }

    fun onLogout() {
        SendbirdSession.signOut()
    }
}

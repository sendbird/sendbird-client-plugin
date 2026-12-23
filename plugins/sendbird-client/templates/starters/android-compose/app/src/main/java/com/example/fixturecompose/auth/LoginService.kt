package com.example.fixturecompose.auth

/**
 * The app's own sign-in. Sendbird connects here after your sign-in succeeds, with that user ID
 * and, when given, the test user's token; in production the token comes from your server.
 * Sendbird disconnects in onLogout.
 */
class LoginService {
    fun onLoginSucceeded(userId: String, token: String? = null) {
        // Sendbird connect goes here.
    }

    fun onLogout() {
        // Sendbird disconnect goes here.
    }
}

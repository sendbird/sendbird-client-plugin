// source: https://github.com/sendbird/sendbird-uikit-android/blob/uikit/3.26.3/uikit/src/main/java/com/sendbird/uikit/SendbirdUIKit.java#L812
// source: https://github.com/sendbird/sendbird-uikit-android/blob/uikit/3.26.3/uikit/src/main/java/com/sendbird/uikit/vm/CreateChannelViewModel.java#L53
// source: https://github.com/sendbird/sendbird-uikit-android/blob/uikit/3.26.3/uikit/src/main/java/com/sendbird/uikit/interfaces/CustomUserListQueryHandler.java
// source: https://github.com/sendbird/sendbird-uikit-android/blob/uikit/3.26.3/uikit/src/main/java/com/sendbird/uikit/interfaces/PagedQueryHandler.java
package com.example.starterbp.view.sendbird

import com.example.starterbp.view.BuildConfig
import com.sendbird.uikit.SendbirdUIKit
import com.sendbird.uikit.interfaces.CustomUserListQueryHandler
import com.sendbird.uikit.interfaces.OnListResultHandler
import com.sendbird.uikit.interfaces.UserInfo

/**
 * The users the new-channel screen offers. Without this, UIKit asks Sendbird for the application's
 * whole user list, which a Sendbird app blocks for client apps by default (and should keep blocked:
 * anyone with the App ID could list every user). The sample offers the test users in
 * SENDBIRD_SAMPLE_USER_IDS instead; UIKit's invite screen uses the same list. In production, list the
 * people a user may chat with from your own server (friends, sellers, agents).
 */
object SampleUsers {
    val ids: List<String> = BuildConfig.SENDBIRD_SAMPLE_USER_IDS
        .split(',')
        .map { it.trim() }
        .filter { it.isNotEmpty() }

    /** Called once from SendbirdSession.init, before the first UIKit screen. */
    fun install() {
        SendbirdUIKit.setCustomUserListQueryHandler(queryHandler)
    }

    // One page: the test users minus the signed-in user.
    private val queryHandler = object : CustomUserListQueryHandler {
        override fun loadInitial(handler: OnListResultHandler<UserInfo>) {
            val me = SendbirdSession.userId
            handler.onResult(ids.filter { it != me }.map(::sampleUser), null)
        }

        override fun loadMore(handler: OnListResultHandler<UserInfo>) {
            handler.onResult(emptyList(), null)
        }

        override fun hasMore(): Boolean = false
    }

    private fun sampleUser(id: String): UserInfo = object : UserInfo {
        override fun getUserId(): String = id
        override fun getNickname(): String = id
        override fun getProfileUrl(): String = ""
    }
}

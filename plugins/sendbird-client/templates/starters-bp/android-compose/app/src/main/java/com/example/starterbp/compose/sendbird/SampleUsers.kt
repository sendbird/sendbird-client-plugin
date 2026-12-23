// source: https://sendbird.com/docs/chat/uikit/v3/jetpack-compose/customization
// source: https://sendbird.com/docs/chat/uikit/v3/jetpack-compose/ref/-sendbird-u-i-kit--compose/com.sendbird.uikit.compose.navigation/sendbird-group-channel-nav-graph.html
// source: https://sendbird.com/docs/chat/uikit/v3/jetpack-compose/ref/-sendbird-u-i-kit--compose/com.sendbird.uikit.compose.channels.group.creation/-channel-creation-screen.html
// source: https://sendbird.com/docs/chat/uikit/v3/jetpack-compose/ref/-sendbird-u-i-kit--compose/com.sendbird.uikit.compose.channels.group.creation/-channel-creation-view-model/index.html
// source: https://sendbird.com/docs/chat/uikit/v3/jetpack-compose/ref/-sendbird-u-i-kit--compose/com.sendbird.uikit.compose.channels.group.creation/-channel-creation-view-model-contract/index.html
// source: https://sendbird.com/docs/chat/uikit/v3/jetpack-compose/ref/-sendbird-u-i-kit--compose/com.sendbird.uikit.core.data.repository/-default-channel-creation-screen-resource-repository/index.html
// source: https://sendbird.com/docs/chat/uikit/v3/jetpack-compose/ref/-sendbird-u-i-kit--compose/com.sendbird.uikit.core.data.model.screen/-channel-creation-screen-resource/index.html
// source: https://sendbird.com/docs/chat/uikit/v3/jetpack-compose/ref/-sendbird-u-i-kit--compose/com.sendbird.uikit.core.data.model.screen/-screen-resource-result/-success/index.html
// source: https://sendbird.com/docs/chat/uikit/v3/jetpack-compose/ref/-sendbird-u-i-kit--compose/com.sendbird.uikit.core.data.model.user/-uikit-user/index.html
// source: https://sendbird.com/docs/chat/uikit/v3/jetpack-compose/ref/-sendbird-u-i-kit--compose/com.sendbird.uikit.core.data.model.user/-customizable-user/index.html
// Checked against the uikit-compose 1.3.6 and uikit-data 1.3.6 AARs (javap).
package com.example.starterbp.compose.sendbird

import androidx.compose.runtime.Composable
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.createSavedStateHandle
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import androidx.navigation.NavController
import com.example.starterbp.compose.BuildConfig
import com.sendbird.uikit.compose.channels.group.creation.ChannelCreationScreen
import com.sendbird.uikit.compose.channels.group.creation.ChannelCreationViewModel
import com.sendbird.uikit.compose.channels.group.creation.ChannelCreationViewModelContract
import com.sendbird.uikit.core.data.model.screen.ChannelCreationScreenResource
import com.sendbird.uikit.core.data.model.screen.ScreenResourceResult
import com.sendbird.uikit.core.data.model.user.ChatUser
import com.sendbird.uikit.core.data.model.user.CustomizableUser
import com.sendbird.uikit.core.data.model.user.UikitUser
import com.sendbird.uikit.core.data.repository.ChannelCreationScreenResourceRepository
import com.sendbird.uikit.core.data.repository.DefaultChannelCreationScreenResourceRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.flowOf

/**
 * The users the new-channel screen offers. Without this, UIKit asks Sendbird for the application's
 * whole user list, which a Sendbird app blocks for client apps by default (and should keep blocked:
 * anyone with the App ID could list every user). The sample offers the test users in
 * SENDBIRD_SAMPLE_USER_IDS instead. In production, list the people a user may chat with from your
 * own server (friends, sellers, agents).
 */
object SampleUsers {
    val ids: List<String> = BuildConfig.SENDBIRD_SAMPLE_USER_IDS
        .split(',')
        .map { it.trim() }
        .filter { it.isNotEmpty() }
}

/**
 * UIKit's new-channel screen with the sample's test users (minus the signed-in user). MainActivity
 * passes it to sendbirdGroupChannelNavGraph as channelCreationScreen.
 */
@Composable
fun SampleChannelCreationScreen(navController: NavController, signedInUserId: String) {
    ChannelCreationScreen(
        navController = navController,
        viewModelContract = viewModel<SampleChannelCreationViewModel>(
            factory = SampleChannelCreationViewModel.factory(signedInUserId),
        ),
    )
}

/** UIKit's own ViewModel creates the channel; only the user list is replaced. */
class SampleChannelCreationViewModel(
    base: ChannelCreationViewModelContract,
    users: List<UikitUser>,
) : ViewModel(), ChannelCreationViewModelContract by base {
    override val userListState: StateFlow<List<UikitUser>> = MutableStateFlow(users).asStateFlow()

    companion object {
        fun factory(signedInUserId: String): ViewModelProvider.Factory = viewModelFactory {
            initializer {
                SampleChannelCreationViewModel(
                    ChannelCreationViewModel(NoUserListRepository(), createSavedStateHandle()),
                    SampleUsers.ids.filter { it != signedInUserId }.map(::SampleUser),
                )
            }
        }
    }
}

// UIKit's default repository creates the channel. prepare and loadMore are replaced so that it never
// asks Sendbird for the application's user list.
private class NoUserListRepository :
    ChannelCreationScreenResourceRepository by DefaultChannelCreationScreenResourceRepository() {
    override fun prepare(): Flow<ScreenResourceResult<ChannelCreationScreenResource>> =
        flowOf(ScreenResourceResult.Success<ChannelCreationScreenResource>(NoUsers))

    override suspend fun loadMore() {}
}

private object NoUsers : ChannelCreationScreenResource {
    override val users: Flow<List<ChatUser>> = flowOf(emptyList())
}

// UikitUser is sealed; CustomizableUser is the type UIKit provides for users the app makes itself.
private data class SampleUser(override val userId: String) : CustomizableUser {
    override val nickname: String get() = userId
    override val profileUrl: String? get() = null
}

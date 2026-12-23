// source: https://sendbird.com/docs/chat/sdk/v4/javascript/getting-started/send-first-message (verified 2026-06-09)
// The core @sendbird/chat package is platform-agnostic — identical init/connect on React Native.
// Type-checked against @sendbird/chat. App ID from the project's config module
// (./config.ts; Expo: process.env.EXPO_PUBLIC_SENDBIRD_APP_ID there); tokens are secrets.
//   - SendbirdChat.init({ appId, modules: [new GroupChannelModule()] })
//   - sb.connect(userId) / sb.connect(userId, accessToken)

import SendbirdChat from '@sendbird/chat';
import { GroupChannelModule } from '@sendbird/chat/groupChannel';
import { SENDBIRD_APP_ID } from './config'; // the project's config module (see config.ts)

export const sb = SendbirdChat.init({
  appId: SENDBIRD_APP_ID,
  modules: [new GroupChannelModule()],
});

// Without a token this works only on a test app that allows sign-in without one; never in production, where anyone with the App ID could sign in as any user.
export async function connectUser(userId: string, accessToken?: string) {
  return accessToken ? sb.connect(userId, accessToken) : sb.connect(userId);
}

// Send: const channel = ...; channel.sendUserMessage({ message: TEXT })
//   .onSucceeded((m) => {}).onFailed((err, m) => {});

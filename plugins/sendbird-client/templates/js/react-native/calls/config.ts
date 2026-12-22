// Rules: knowledge/curated/js/setup.md "App ID" (the `config` and `expo` rows). No SDK API here.
// The project's config module: the other templates in this folder import the App ID from here. When the project
// already has one (for example src/sendbird/config.ts), export SENDBIRD_APP_ID from it instead of adding this file.
// - No env loader (`tier2.appIdSource` is `config`): keep the value here. Never add an env loader or Node types to
//   read it; a bare React Native project has neither, so `process.env` does not type-check there.
// - Expo (`expo`): export process.env.EXPO_PUBLIC_SENDBIRD_APP_ID instead (dot notation only).
// App IDs are not secret; access and session tokens never go here.
export const SENDBIRD_APP_ID = 'YOUR_SENDBIRD_APP_ID';

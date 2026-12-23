/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_SENDBIRD_APP_ID?: string;
  readonly VITE_SENDBIRD_SAMPLE_USER_IDS?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}

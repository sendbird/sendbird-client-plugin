// source: https://sendbird.com/docs/chat/sdk/v4/javascript/application/authenticating-a-user/authentication
//
// BP13: show the error code and choose the next step from the verified error table.
import { SendbirdErrorCode } from '@sendbird/chat';

export interface ErrorView {
  code?: number;
  text: string;
  /** true when the user has to sign in again (the token or the user is no longer valid) */
  signInAgain: boolean;
}

const NEEDS_TOKEN = new Set<number>([
  SendbirdErrorCode.USER_AUTH_DELETED_OR_NOT_FOUND, // 400301
  SendbirdErrorCode.SESSION_TOKEN_EXPIRED, // 400302
]);

const SIGN_IN_AGAIN = new Set<number>([
  SendbirdErrorCode.USER_AUTH_DEACTIVATED, // 400300
  SendbirdErrorCode.USER_AUTH_DELETED_OR_NOT_FOUND, // 400301
  SendbirdErrorCode.SESSION_TOKEN_EXPIRED, // 400302
  SendbirdErrorCode.SESSION_REVOKED, // 400310
]);

// tokenSent: whether connect sent a session token. Without one, 400301 (a user the application has never
// seen) and 400302 mean the application does not allow connecting with a user ID alone, or this user has
// been issued a token; signing in again sends no token either, so the text points at the token hook instead.
export function describeError(error: unknown, tokenSent = true): ErrorView {
  const code = typeof (error as { code?: unknown })?.code === 'number' ? (error as { code: number }).code : undefined;
  const message = error instanceof Error ? error.message : String(error);
  if (code !== undefined && NEEDS_TOKEN.has(code) && !tokenSent) {
    return { code, text: `Sign-in needs a session token (${code}). Return one from fetchSessionToken in src/auth/token.ts.`, signInAgain: true };
  }
  if (code !== undefined && SIGN_IN_AGAIN.has(code)) {
    return { code, text: `Sign in again (${code}).`, signInAgain: true };
  }
  if (code === SendbirdErrorCode.CONNECTION_REQUIRED) {
    return { code, text: `Not connected yet (${code}). Try again once the status shows Connected.`, signInAgain: false };
  }
  if (code === SendbirdErrorCode.NETWORK_ERROR) {
    return { code, text: `Network problem (${code}). The SDK reconnects by itself.`, signInAgain: false };
  }
  return { code, text: code !== undefined ? `Error ${code}: ${message}` : message, signInAgain: false };
}

# Setting up Readback

Readback uses two accounts of your own. Kenpath supplies the voice and Google Gemini prepares the words. Setup takes about five minutes.

## 1. Open the app

You need a Mac with an Apple M-series chip running macOS 13 or later. To check, choose **Apple menu → About This Mac**.

Double-click `Readback-Mac.zip`, drag **Readback.app** into **Applications**, and open it there. In the Readback window, click **API Keys**.

If macOS says it can't verify the developer, that's because this is a personal build that isn't notarized. If you trust your copy, try to open it once. Then go to **System Settings → Privacy & Security** and click **Open Anyway**. See [Apple's instructions](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac).

## 2. Get your Kenpath voice key

1. In Readback, click **Get key ↗** beside **Kenpath**, or open [Kenpath API keys](https://platform.kenpathlabs.com/dashboard/keys).
2. Sign up or sign in.
3. On the API keys page, create a key. Name it *Readback* if asked.
4. Copy the full key while it is visible. It begins with `sk_live_`.
5. Back in Readback, paste it into the **Kenpath** box and click **Save**. Look for *Saved to Keychain*.

## 3. Get your Google Gemini key

1. Click **Get key ↗** beside **Google Gemini**, or open [Google AI Studio API keys](https://aistudio.google.com/api-keys).
2. Sign in with your own Google account and finish the welcome screen.
3. If a key is already listed, use its copy button. Otherwise click **Create API key**, name it *Readback* if asked, and choose the default project or create one called *Readback*. A project is just the folder Google uses to track your API usage.
4. Back in Readback, paste the key into the **Google Gemini** box, click **Save**, then **Done**.

See [Gemini pricing](https://ai.google.dev/gemini-api/docs/pricing). The default daily limit in Readback is US$0.05.

## 4. Hear your first paragraph

Paste this into the main window:

> The seminar starts at noon (bring your notes). Lunch follows.

Choose **Academic prose** and click **Read aloud**. You should hear the two sentences without the aside in parentheses.

To read text in another app, select a paragraph there and press **Option–Shift–R**. The first time, your Mac may ask you to enable Readback under **System Settings → Privacy & Security → Accessibility**. Pasting text directly into Readback works without that permission.

## Keeping your keys safe

Each key is a private code for your account. Paste it only into its matching Readback box. Readback keeps the keys in your Mac's Keychain, where you can see them as *Readback – Kenpath* and *Readback – Google Gemini* in Keychain Access. You can check usage or revoke a key at any time on the provider's API keys page.

# Appium Setup -- Kloud eSIM Android App Testing

Local, open-source setup for AI-agent-driven testing of the Kloud eSIM Android app
(`com.kloudstack.esim.android`) using Appium + Mobile-MCP against a real physical device.

## Why a real device instead of an emulator

Two infrastructure paths were tried first and ruled out:

1. **Hostinger VPS** (`srv1151683.hstgr.cloud`) -- no `/dev/kvm` and no `vmx`/`svm` CPU flags
   exposed to the guest. Nested virtualization isn't available, so an Android emulator would
   run unaccelerated (too slow to be usable). The VPS is also already running production
   workloads (Postiz + Temporal stack, n8n, several client apps) with limited free RAM, so
   it's not a good place to add a resource-heavy emulator anyway.
2. **Local Windows laptop (ARM64 / Snapdragon)** -- Google does not currently publish the
   `emulator` package for Windows-on-ARM64 hosts via the standard `sdkmanager` repository
   (checked both stable and canary channels -- package doesn't list at all for this host arch).

Conclusion: skip the emulator entirely and drive a real Android phone over USB. This is free,
fully open source, and arguably better test fidelity than an emulator anyway.

## Stack

- **JDK 17** (Microsoft Build of OpenJDK) -- required by Android SDK cmdline-tools
- **Android SDK Platform-Tools** (`adb`) -- no full Android Studio needed
- **[Appium](https://appium.io/)** (Apache-2.0) + `uiautomator2` driver -- Android automation engine
- **[Mobile-MCP](https://github.com/mobile-next/mobile-mcp)** (`@mobilenext/mobile-mcp`, Apache-2.0) --
  exposes tap/swipe/screenshot/element tools over MCP so an LLM agent can drive the device directly,
  the same way `claude-in-chrome` drives a browser

## Setup steps

### 1. JDK + Android SDK platform-tools

```powershell
winget install --id Microsoft.OpenJDK.17 -e

# Download cmdline-tools from https://developer.android.com/studio#command-tools
# Extract so the structure is: %LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest\bin\...

$sdkRoot = "$env:LOCALAPPDATA\Android\Sdk"
setx ANDROID_HOME $sdkRoot
setx ANDROID_SDK_ROOT $sdkRoot

& "$sdkRoot\cmdline-tools\latest\bin\sdkmanager.bat" "platform-tools" --sdk_root=$sdkRoot
```

### 2. Appium

```powershell
npm install -g appium
appium driver install uiautomator2
```

### 3. Enable Developer Options + USB debugging on the phone (Samsung One UI)

1. **Settings -> About phone -> Software information -> tap "Build number" 7 times**
   (nested one level deeper than stock Android -- not directly under About phone)
2. **Settings -> Security and privacy -> Auto Blocker -> turn off** (or disable just the USB
   debugging restriction if your One UI version exposes granular toggles). Samsung's Auto
   Blocker blocks USB debugging by default and gives no error explaining why -- it just silently
   refuses.
3. **Settings -> Developer options -> USB debugging -> on**
4. Connect via USB, tap **Allow** on the "Allow USB debugging?" phone prompt (check "Always
   allow from this computer" to avoid re-authorizing every session)

### 4. Verify device connection

```powershell
adb devices -l
# Should show: <serial>   device   product:... model:... device:...
# (if it shows "unauthorized", check the phone screen for the trust prompt)

adb shell pm list packages | findstr kloud
# com.kloudstack.esim.android
```

### 5. Register Mobile-MCP

```powershell
claude mcp add mobile-mcp -s user -- npx -y @mobilenext/mobile-mcp@latest
```

Restart Claude Code for the new MCP server to load.

## Notes

- Keep the phone plugged in, screen unlocked, with USB debugging on for any automated session.
- If the device drops to "unauthorized" again (e.g. after a reboot), just re-tap Allow on the phone.
- This setup is Android-only. iOS automation (XCUITest) requires macOS/Xcode to build and sign
  WebDriverAgent -- not achievable from this Windows/Android-device setup. See separate notes on
  cloud device farms (BrowserStack App Automate / App Live) if iOS coverage is needed later.

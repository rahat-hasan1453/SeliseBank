# Session digest: Env Setup

User messages and Claude's replies only (no tool output, images or code dumps).

## User

https://github.com/rahat-hasan1453/SeliseBank
clone this repo to this folder. i have already uploaded the zip file in both github and in the local folder.

### Claude

The repo is now cloned into `/Users/rahat/SeliseBank` on the `main` branch, tracking `origin/main`. The working tree is clean, so your local zip file matches the one in GitHub.

The repo contains only that zip, `prime-now-main (1).zip`, in a single commit ("Uploaded the file"). It isn't extracted. I can unzip it if you want the project files in the folder. I'd extract into a subfolder rather than the repo root.

## User

unzip it into a subfolder

### Claude

The zip is extracted to `/Users/rahat/SeliseBank/prime-now/prime-now-main/`. It looks like a Flutter project. It has `pubspec.yaml`, `lib`, `android`, `ios`, `web`, `assets`, `shaders` and `test` folders, plus `README.md` and `DESIGN_SYSTEM.md`.

I haven't committed anything. Git will show `prime-now/` as untracked.

## User

commit and push it and delate previous commit

### Claude

The new commit `59d4072` ("Add prime-now project") is pushed to `origin/main`. I deleted the old "Uploaded the file" commit and force-pushed over it, so it's gone from GitHub's `main`. The new commit is now the only one.

The commit contains only the `prime-now/` folder, so the zip is no longer in the repo. It's still in your local folder and `git status` doesn't list it, so something in your git ignore rules is probably skipping `.zip` files.

## User

Run the Flutter app

### Claude

I can't run it yet because Flutter isn't installed on this Mac. I checked the PATH, the usual install folders and Homebrew, and found nothing.

The project needs Dart `^3.13.5`, so it needs a recent Flutter. Installing it is a download of well over 1 GB, so I'd like your OK first. I'd run:

```bash
brew install --cask flutter
```

After that I'd run `flutter pub get`, then `flutter run -d chrome`. The README says the web build opens the design-system gallery. Chrome is the simplest target because it needs no Xcode or Android setup. If you'd rather use the iOS Simulator, I can do that instead, but it needs Xcode to be set up.

Should I go ahead with the install, and run it on Chrome?

## User

<bash-input>brew install --cask flutter</bash-input><bash-stdout>==&gt; Auto-updating Homebrew...
Adjust how often this is run with `$HOMEBREW_AUTO_UPDATE_SECS` or disable with
`$HOMEBREW_NO_AUTO_UPDATE=1`. Hide these hints with `$HOMEBREW_NO_ENV_HINTS=1` (see `man brew`).
==&gt; Downloading https://ghcr.io/v2/homebrew/core/portable-ruby/blobs/sha256:832729e175b3c0864c8417ebc2bdcf1509e3856a08bd866c8bb0de806da6964e
#################################################################### 100.0%
==&gt; Pouring portable-ruby-4.0.10.arm64_big_sur.bottle.tar.gz
==&gt; Homebrew collects anonymous analytics.
Read the analytics documentation (and how to opt-out) here:
  https://docs.brew.sh/Analytics
No analytics have been recorded yet (nor will be during this `brew` run).

==&gt; Homebrew is run entirely by unpaid volunteers. Please consider donating
  https://github.com/Homebrew/brew#-donations

==&gt; Auto-updated Homebrew!
Updated 2 taps (homebrew/core and homebrew/cask).
==&gt; New Formulae
ade: Graph construction, manipulation, and processing framework
apicula: Open source tools for Gowin FPGAs
dezoomify-cli: Download zoomable images from museum websites, image galleries, and map viewers
globus-cli: Command-line interface to Globus
goose-lang: Systems programming language with flat, pointer-free data structures
gtk4-layer-shell: GTK4 library to create desktop components using the Layer Shell Wayland protocol
jotter: Jupyter notebook TUI with Vim keys, inline plots and rendered LaTeX
lan-orangutan: Self-hosted network scanner and device inventory with a web dashboard
libpkl: C library calling into Pkl's message passing API
libxml++@2: C++ wrapper for libxml
meow: High-performance, rule-based tunneling proxy kernel
nextpnr-himbaechel: Portable FPGA place and route tool for Gowin FPGAs
oscar64: C/C++ cross-compiler, assembler, and runtime for Commodore 64 and 6502
php@8.5: General-purpose scripting language
postgresql@19: Object-relational database system
ssh-tpm-agent: SSH agent for Trusted Platform Module (TPM) key storage

You have 12 outdated formulae installed.

==&gt; Fetching downloads for: flutter
✔︎ Cask flutter (3.50.1)                        Downloaded    2.1GB/  2.1GB
==&gt; Installing Cask flutter
==&gt; Moving App Suite 'flutter' to '/opt/homebrew/share/flutter'
==&gt; Linking Binary 'dart' to '/opt/homebrew/bin/dart'
==&gt; Linking Binary 'flutter' to '/opt/homebrew/bin/flutter'
🍺  flutter was successfully installed!</bash-stdout><bash-stderr></bash-stderr>

### Claude

It's still compiling. I'll open it in the built-in browser once the server is up.

### Claude

The app is compiling for the web. I'll open it once the server is ready.

### Claude

Flutter is installed and the app is building. It should be served at http://localhost:8080 once compilation finishes, and I'll tell you when it's up.

My first attempt, `flutter run -d chrome`, exited straight after starting ("Application finished"). I switched to the `web-server` device, which keeps running.

`pub get` also changed 4 dependency versions in `pubspec.lock`, so that file will show as modified in git. I haven't committed anything.

## User

<task-notification>
<task-id>b0lx71ych</task-id>
<tool-use-id>toolu_01D58msxzJT3bdx6azUaNxqk</tool-use-id>
<output-file>/private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/tasks/b0lx71ych.output</output-file>
<status>completed</status>
<summary>Monitor "Wait for Flutter web server ready" stream ended</summary>
<event>h List all available interactive commands.
d Detach (terminate "flutter run" but leave application running).
c Clear the screen
q Quit (terminate the application on the device).</event>
If this event is something the user would act on now, send a PushNotification. Routine or benign output doesn't need one.
</task-notification>

### Claude

Still loading (debug builds are slow on first load). Let me wait and re-check.

### Claude

The Flutter app is running at http://localhost:8080, and it's open in the built-in browser pane. It starts on the "Welcome to Prime NOW" screen, which has "Get started" and "I already have an account" buttons.

I only looked at that first screen and didn't click through any flows. The README says the design-system gallery is at `localhost:8080/#/gallery`.

The dev server keeps running in the background. To pick up code changes, hot-reload by restarting it. Tell me if you'd like me to stop it or click through the Dashboard, Transfer and other flows.

## User

<task-notification>
<task-id>b58av7k6m</task-id>
<tool-use-id>toolu_01PBbKmTaZVCK6d8cvt6tkst</tool-use-id>
<output-file>/private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/tasks/b58av7k6m.output</output-file>
<status>completed</status>
<summary>Background command "flutter run -d chrome --web-port 8080 &gt; /private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/scratchpad/run.log 2&gt;&amp;1 &amp;
sleep 90; tail -15 /private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/scratchpad/run.log" completed (exit code 0)</summary>
</task-notification>

### Claude

That notification is for my first, abandoned `flutter run -d chrome` attempt, which had already exited. The app still runs from the second launch at http://localhost:8080. Nothing else is needed.

## User

i want to run in iOS simulator

### Claude

I can't run it in the iOS Simulator yet because this Mac doesn't have full Xcode. Only the command-line tools are installed, and the simulator and Flutter's iOS builds both need the full app.

To set it up:

1. Install **Xcode** from the Mac App Store (free, large download). Open it once so it can install its components.
2. Run this in your terminal, since it needs your password and I can't run it:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

3. Then run these two, which I can do for you:

```bash
sudo xcodebuild -runFirstLaunch
```

```bash
brew install cocoapods
```

If Flutter's `flutter doctor` asks for an iOS simulator runtime, you can download it in Xcode under Settings → Components.

Tell me once Xcode is installed and the `xcode-select` command has run. I'll then open the simulator panel, run `flutter run` on an iPhone simulator, and check it on screen. The web version keeps running at http://localhost:8080 in the meantime.

## User

<bash-input>sudo xcode-select -s /Applications/Xcode.app/Contents/Developer</bash-input><bash-stdout>Password:
[The user typed into the terminal pane (tab 1) while this command was running, so output after that point is not included; it may still be running there, or they may have stopped it. Use read_terminal with tab_id "1" to check on it.]</bash-stdout><bash-stderr></bash-stderr>

### Claude

The switch worked. Xcode 26.4.1 is now active. Next I'll finish the first-launch setup and check Flutter's iOS toolchain.

### Claude

CocoaPods is installed. Two steps need your password, so please run them in your terminal:

```bash
sudo xcodebuild -runFirstLaunch
```

That installs Xcode's components. Then check for an iOS Simulator runtime:

```bash
xcrun simctl list runtimes
```

It currently lists none. If it's still empty after the first command, download one in Xcode under Settings → Components (iOS Simulator). You can also run `xcodebuild -downloadPlatform iOS` from the terminal. Tell me when a runtime shows up, and I'll attach the simulator and run the app.

## User

<bash-input>sudo xcodebuild -runFirstLaunch</bash-input><bash-stdout>Password:
[The user typed into the terminal pane (tab 2) while this command was running, so output after that point is not included; it may still be running there, or they may have stopped it. Use read_terminal with tab_id "2" to check on it.]</bash-stdout><bash-stderr></bash-stderr>

### Claude

First-launch setup finished, but there's still no iOS Simulator runtime installed. Download one with this command, which is a few GB:

```bash
xcodebuild -downloadPlatform iOS
```

Tell me when it finishes. I'll then attach the simulator and run the app.

## User

<bash-input>brew install cocoapods</bash-input><bash-stdout>==&gt; Would install 1 formula:
cocoapods 1.17.0_1 (8.4MB)
==&gt; Would install 2 dependencies for cocoapods:
libyaml  0.2.7
ruby     4.0.10
==&gt; Would upgrade 1 dependency for cocoapods:
ca-certificates 2026-10-20 -&gt; 2026-11-05
==&gt; Do you want to proceed with the installation? [y/n]
[The user typed into the terminal pane (tab 3) while this command was running, so output after that point is not included; it may still be running there, or they may have stopped it. Use read_terminal with tab_id "3" to check on it.]</bash-stdout><bash-stderr></bash-stderr>

### Claude

Your `brew install cocoapods` collided with my install, which was still finishing. It hit a lock and quit. That's harmless, because CocoaPods 1.17.0 is already installed (`pod --version` works).

It warns that your terminal should use UTF-8. If you want to silence it, run this:

```bash
echo 'export LANG=en_US.UTF-8' >> ~/.zshrc
```

The remaining blocker is the iOS Simulator runtime, which still shows nothing. Run this to download it:

```bash
xcodebuild -downloadPlatform iOS
```

Tell me when it finishes and I'll run the app on a simulator.

## User

amake banglay step by step bolo

## User

[Image: source: /private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/images/1.png]

### Claude

আপনার স্ক্রিনে "Set up the iOS simulator" দেখাচ্ছে। Xcode ইনস্টল হয়ে গেছে, কিন্তু iOS Simulator runtime এখনো নেই। নিচের ধাপগুলো অনুসরণ করুন।

**পদ্ধতি ১: Xcode দিয়ে (ছবির বাটন)**

1. ছবির নিচের **Open Xcode** বাটনে ক্লিক করুন।
2. Xcode প্রথমবার খুললে "Select additional platforms" ধরনের একটি উইন্ডো আসতে পারে। সেখানে **iOS** টিক দেওয়া আছে কিনা দেখুন।
3. **Download & Install** ক্লিক করুন। এটা কয়েক GB, তাই কিছুক্ষণ লাগবে। ডাউনলোড শেষ না হওয়া পর্যন্ত অপেক্ষা করুন।
4. উইন্ডো না এলে মেনু থেকে **Xcode → Settings → Components** (macOS ২৬-এ **Platforms**) এ যান। **iOS** এর পাশে **Get** বা **Download** ক্লিক করুন।

**পদ্ধতি ২: টার্মিনাল দিয়ে**

এই কমান্ডটি টার্মিনালে চালান:

```bash
xcodebuild -downloadPlatform iOS
```

**তারপর**

1. ডাউনলোড শেষ হলে ওই প্যানেলে "Install Simulator" এর পাশে টিক চিহ্ন চলে আসবে।
2. আমাকে জানান, "হয়ে গেছে" লিখলেই চলবে।
3. আমি তখন একটি iPhone simulator চালু করব এবং `flutter run` দিয়ে অ্যাপটি তাতে চালাব।

আটকে গেলে বা কোনো error দেখলে সেটার স্ক্রিনশট দিন।

## User

[Image: source: /private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/images/2.png]

### Claude

এটা Xcode-এর "Clone a repository" উইন্ডো। এখানে GitHub token দেওয়ার দরকার নেই, কারণ repo আগেই আপনার Mac-এ clone করা আছে। এটা বন্ধ করে simulator ডাউনলোডে ফিরে যান।

1. **Cancel** বাটনে ক্লিক করুন। কোনো token বা account লিখবেন না।
2. পেছনের উইন্ডোতে (যেখানে URL দেখা যাচ্ছে) **Done** ক্লিক করুন, তারপর উইন্ডোটা বন্ধ করুন। **Clone** ক্লিক করবেন না।
3. মেনু থেকে **Xcode → Settings** খুলুন (শর্টকাট: `⌘ ,`)।
4. **Components** ট্যাবে যান। macOS ২৬-এ নামটা **Platforms** হতে পারে।
5. **iOS** এর পাশে **Get** বা **Download** ক্লিক করুন।
6. ডাউনলোড শেষ হওয়া পর্যন্ত অপেক্ষা করুন। এটা কয়েক GB, তাই সময় লাগবে।

Settings-এ না পেলে টার্মিনালে এই কমান্ড চালান:

```bash
xcodebuild -downloadPlatform iOS
```

ডাউনলোড শেষ হলে আমাকে জানান। তখন simulator চালু করে অ্যাপ রান করব।

## User

hoye gese, ekhon app run koro

### Claude

iPhone 17 Pro simulator চালু হচ্ছে এবং অ্যাপ build হচ্ছে। প্রথমবার Xcode build ও pod install-এ কিছুক্ষণ লাগবে। শেষ হলে জানাব।

## User

<task-notification>
<task-id>bhxu8bqax</task-id>
<tool-use-id>toolu_012nS1udME9hQgz43ajUWzpc</tool-use-id>
<output-file>/private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/tasks/bhxu8bqax.output</output-file>
<status>failed</status>
<summary>Background command "export LANG=en_US.UTF-8 &amp;&amp; flutter run -d F007FAA0-4AF6-4E3D-B668-4C4E691F86F8 &gt; /private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/scratchpad/ios.log 2&gt;&amp;1 &lt; &lt;(tail -f /dev/null)" failed with exit code 1</summary>
</task-notification>

## User

<task-notification>
<task-id>bela3hmhw</task-id>
<tool-use-id>toolu_01NPQQzFxeh583gJUknEY6X6</tool-use-id>
<status>stopped</status>
<summary>Background shell command didn't finish before the previous session ended</summary>
<note>No completion record was found for it in the previous session. It may have been stopped (via the UI, Monitor timeout, or agent teardown — these leave no transcript marker), or it may have been running when the previous Claude Code process exited. Check the output file for partial results before assuming it completed.</note>
</task-notification>

## User

run the app in iOS simulator

### Claude

iOS Simulator-এ অ্যাপ build শুরু হয়েছে। আগের বার disk ভরে যাওয়ায় build ব্যর্থ হয়েছিল। এখন ২৬GB ফাঁকা আছে। প্রথম build-এ কয়েক মিনিট লাগবে, শেষ হলে জানাব।

## User

<task-notification>
<task-id>b3x80a9c2</task-id>
<tool-use-id>toolu_012EXBjDmdimbHEUYF1PDj8k</tool-use-id>
<output-file>/private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/tasks/b3x80a9c2.output</output-file>
<status>completed</status>
<summary>Monitor "Wait for iOS build result" stream ended</summary>
<event>Launching lib/main.dart on iPhone 17 Pro in debug mode...
Running Xcode build...
Xcode build done.                                           111.6s
[IMPORTANT:flutter/shell/platform/darwin/graphics/FlutterDarwinContextMetalImpeller.mm(45)] Using the Impeller rendering backend (Metal).
Syncing files to device iPhone 17 Pro...                           305ms
Flutter run key commands.
r Hot reload. 🔥🔥🔥
R Hot restart.
h List all available interactive commands.
d Detach (terminate "flutter run" but leave application running).
c Clear the screen
q Quit (terminate the application on the device).
A Dart VM Service on iPhone 17 Pro is available at: http://127.0.0.1:58962/ursV1mzx8T8=/
The Flutter DevTools debugger and profiler on iPhone 17 Pro is available at: http://127.0.0.1:58962/ursV1mzx8T8=/devtools/?uri=ws://127.0.0.1:58962/ursV1mzx8T8=/ws</event>
If this event is something the user would act on now, send a PushNotification. Routine or benign output doesn't need one.
</task-notification>

### Claude

অ্যাপটি এখন iPhone 17 Pro simulator-এ চলছে। "Welcome to Prime NOW" স্ক্রিন দেখা যাচ্ছে, সাথে "Get started" ও "I already have an account" বাটন আছে। আমি শুধু এই প্রথম স্ক্রিনটা দেখেছি, বাকি flow এখনো ঘুরে দেখিনি।

- **Build:** প্রথম build-এ প্রায় ১১২ সেকেন্ড লেগেছে।
- **Hot reload:** `flutter run` ব্যাকগ্রাউন্ডে চলছে, তাই কোড বদলালে hot reload কাজ করবে।
- **Disk:** আগের বার disk ভরে গিয়ে build ব্যর্থ হয়েছিল। এখন ২৬GB ফাঁকা আছে। disk আবার ভরে গেলে build ব্যর্থ হতে পারে।

চাইলে আমি Dashboard, Transfer, Pay Bill ও Add Money flow ঘুরে দেখতে পারি।

## User

<task-notification>
<task-id>bv11g0tjq</task-id>
<tool-use-id>toolu_015XrYzf599w3rGRHy4QykUz</tool-use-id>
<output-file>/private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/tasks/bv11g0tjq.output</output-file>
<status>completed</status>
<summary>Background command "cd /Users/rahat/SeliseBank/prime-now/prime-now-main &amp;&amp; export LANG=en_US.UTF-8 &amp;&amp; flutter run -d F007FAA0-4AF6-4E3D-B668-4C4E691F86F8 &gt; /private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/scratchpad/ios.log 2&gt;&amp;1 &lt; &lt;(tail -f /dev/null)" completed (exit code 0)</summary>
</task-notification>

### Claude

আগের বার্তায় আমি বলেছিলাম `flutter run` ব্যাকগ্রাউন্ডে চলছে এবং hot reload কাজ করবে। সেটা এখন সঠিক নয়। `flutter run` প্রসেসটা exit code 0 দিয়ে শেষ হয়ে গেছে।

অ্যাপটা simulator-এ ইনস্টল করা আছে এবং চালানোও যাবে। তবে কোড বদলালে hot reload বা hot restart আর কাজ করবে না।

hot reload লাগলে আমি `flutter run` আবার চালাতে পারি। কোনো পরিবর্তন না করলে অ্যাপ যেমন আছে তেমনই থাকবে।

## User

<local-command-caveat>The command below was run directly in Claude Code, not sent to you as a request, and its output goes straight to the user. It's recorded here as context for later messages.</local-command-caveat>

## User

<command-name>/model</command-name>
            <command-message>model</command-message>
            <command-args>claude-opus-5-5</command-args>

## User

<local-command-stdout>Set model to `claude-opus-5-5`</local-command-stdout>

## User

So, I have a new task, We are creating a Generic Fintech banking app which can be pitched into any banks. As we already build this prime Now app, so we are keeping the functionality but we will make changes on UI and UX level. Did you get my point...??

basically we will work on 

* Dashboard 
* Navigation 
* Basic Interaction + Menu
* Transfer Fund
* Bill Payment
* Add Money
* Recharge
* Scan & Pay

these flows. 
We need to focus on the UX mostly. but don't compromise the UI quality. 

and within two days, have to build the product and pitch to a bank. So, make a concreate execution plan.

### Claude

Yes, I get it. You want to keep Prime NOW's working features and rebuild the look and feel into a brand-neutral banking app that any bank can picture as its own. Here's the plan, based on what's already in the code.

## What we already have
- **All 8 flows already exist.** Dashboard, Transfer, Bill Pay, Add Money, Recharge (`features/topup`) and Scan & Pay (`transfer/qr_scanner.dart`, uses `mobile_scanner`) all have screens and tests. Nothing has to be built from scratch.
- **There's a design system** (`lib/design_system/`) with tokens and a skin system (`PNSkin`: purple, blue, pink, black). We can turn that into "one file changes the bank's brand."
- **The problems:**
  - "Prime NOW" appears 330 times across 95 files.
  - There are about 30 feature folders, and most are out of scope (Family, Wealth, SME, Buddy, Circle, Loan…).
  - The codebase is about 100k lines, so a rewrite in 2 days isn't possible.

**Strategy: re-skin, simplify and polish. Don't rewrite.** Hide what's out of scope behind flags rather than deleting it. Make every flow follow one consistent pattern.

## Pitch hook: white-label in one switch
A `BrandConfig` file holds the bank name, logo, primary colours, currency and app name. A hidden toggle in the demo swaps between 2–3 sample banks live. That shows "this can be your bank" in about 5 seconds, which matters more than any single screen.

## One UX pattern for every money flow
**Who/What → Amount → Review → Confirm (PIN) → Success (with receipt and share)**
- Recents and favourites come first, so a repeat payment takes 2 taps.
- Smart defaults: last-used account and suggested amounts.
- One amount keypad, one review card and one success screen, shared by all 5 money flows.
- Every input has an inline error and an empty state, and you can always go back.

## Day 1: foundation + Dashboard + Navigation + Transfer

| Time | Work | Done when |
|---|---|---|
| 1st 2h | Create a new branch. Add `BrandConfig` and swap the "Prime NOW" strings and logo for neutral names. Hide out-of-scope features with flags. | The app runs as "Your Bank," with only the 8 flows visible |
| 2h | **Navigation + Menu:** a 4–5 tab bottom bar (Home · Payments · Scan · Cards/Accounts · More) with Scan in the centre. A clear menu or "More" screen. | Every flow is reachable in ≤2 taps |
| 3h | **Dashboard:** a balance card with hide/show, a quick-action grid for the 6 actions, recent transactions and one promo slot. Cut the widget-grid complexity. | A banker understands the home screen in 3 seconds |
| 3h | **Transfer:** rebuilt on the shared pattern. Build the shared keypad, review and success components here. | The full happy path works, plus 1 error state (low balance) |
| End of day | Run on the iOS Simulator. You review it and leave notes. | — |

## Day 2: remaining flows + polish + pitch

| Time | Work | Done when |
|---|---|---|
| 2h | **Bill Payment:** a biller grid by category, saved billers, fetch and show the bill amount, then pay. | Happy path + "no due bill" state |
| 1.5h | **Recharge:** pick a contact or number, auto-detect the operator, suggested packs or amounts. | Happy path |
| 1.5h | **Add Money:** source (card or bank), amount, then confirm. | Happy path |
| 1.5h | **Scan & Pay:** a camera view with a **demo "simulate scan" button** (the simulator has no camera), then merchant details, amount and pay. Also a "My QR" page for receiving. | Works on the simulator and a real phone |
| 2h | **Polish pass:** consistent motion, haptics, loading skeletons, dark/light, and the brand-switch demo. Fix anything that looks off. | Nothing breaks on the demo path |
| 1h | **Pitch prep:** a 5-minute demo script, demo data (realistic names and amounts), screen recording as a backup, and an iPhone build. | You've rehearsed it twice |

## Rules for the 2 days
- **Cut-line:** if we fall behind, Add Money and Recharge get only the shared-pattern re-skin. Dashboard, Transfer and Scan & Pay must be excellent, because that's where bankers look.
- **Demo path over completeness.** Every flow needs a perfect happy path and 1 good error state. Edge cases come after the pitch.
- **Two review checkpoints:** end of Day 1 and midday Day 2. That keeps feedback from piling up at the end.
- **Disk space:** it hit 0 once. Keep 15GB+ free during builds.

## Open questions
1. **Target bank:** do you know which bank? If yes, use its colours and logo as the default brand. If not, we use a neutral "Your Bank" brand plus 2 sample brands.
2. **Currency and locale:** keep ৳ BDT with Lakh grouping, or make it generic?
3. **Demo device:** a real iPhone, or the simulator on a projector? A real iPhone needs an Apple developer signing setup, so that should be sorted early on Day 2.
4. **Design input:** are there Figma frames for the new look, or do I design directly in code from the existing design system?
5. **Team:** is it just you and me, or are other developers or designers working in parallel?

I can start Day 1 now with a neutral placeholder brand, or wait until you share the bank's name and colours. Which do you prefer?

## User

eta kivabe plan korteso...

## User

[Image: source: /private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/images/3.png]

### Claude

এই ধাপের কাজ তিনটা: নতুন branch, `BrandConfig`, আর out-of-scope feature লুকানো। কোড দেখে প্রতিটার পরিকল্পনা নিচে দিলাম।

## ১. নতুন branch
```bash
git checkout -b generic-bank
```
`main`-এ Prime NOW যেমন আছে তেমনই থাকবে। সব নতুন কাজ এই branch-এ হবে, তাই কিছু ভুল হলে সহজে ফেরত যাওয়া যাবে।

## ২. `BrandConfig`: ব্যাংকের পরিচয় এক জায়গায়
এখন "Prime NOW" নামটা কোডের ৯৫টা ফাইলে ছড়িয়ে আছে, মোট ৩৩০ বার। যেমন `'Prime NOW Transaction Account'`, `'Log out of Prime NOW?'`, `'Your Prime NOW QR code'`। লোগোও সরাসরি `assets/brand/logo_*.png` থেকে আসে।

আমি একটা নতুন ফাইল বানাব, `lib/brand/brand_config.dart`:

```dart
class BrandConfig {
  final String bankName;      // "Your Bank"
  final String appName;       // "Your Bank App"
  final String logoAsset;     // assets/brand/yourbank_logo.png
  final Color primary;        // ব্যাংকের মূল রং
  final List<Color> heroGradient;
  final String currencySymbol; // ৳ / $ / €
}
```

তারপর তিনটা কাজ করব:
- **String বদলানো:** ৩৩০টা `'Prime NOW'` বদলে `brand.bankName` করব। যেমন `'Log out of ${brand.bankName}?'`। এটা বেশিরভাগ search-replace, তবে প্রতিটা জায়গা দেখে বদলাব যাতে বাক্য ঠিক থাকে।
- **লোগো:** একটা neutral placeholder লোগো বানাব, আর সব জায়গায় লোগো `brand.logoAsset` থেকে আসবে।
- **রং:** এখন যে skin system আছে (`PNSkin`: purple/blue/pink/black), সেটাকে `BrandConfig`-এর সাথে যুক্ত করব। ফলে ব্যাংক বদলালে রংও বদলে যাবে।

এর সাথে ২–৩টা sample ব্যাংকের config রাখব, যেমন "Your Bank", "Green Bank" আর "Blue Bank"। Pitch-এর সময় live switch করে দেখানো যাবে যে এক জায়গায় বদলালেই পুরো অ্যাপ অন্য ব্যাংকের হয়ে যায়।

iOS-এর অ্যাপ নাম (`Info.plist`-এর `CFBundleDisplayName`) আর web title (`'Prime NOW'`) neutral করব।

## ৩. Feature flag দিয়ে বাকি feature লুকানো
ড্যাশবোর্ডে এখন ২০টার বেশি app আছে (`PNApp` enum), যেমন Family, Wealth, Loan, NOW Advance, WeGrow, Split NOW, Business ইত্যাদি। আমাদের দরকার শুধু ৮টা flow।

```dart
class FeatureFlags {
  static const enabled = {
    PNApp.transfer, PNApp.pay, PNApp.topup,
    PNApp.addmoney, PNApp.scan, PNApp.transactions,
  };
}
```

- Dashboard, menu আর search শুধু `enabled` লিস্টের feature দেখাবে।
- **কোড মুছব না,** শুধু লুকাব। এতে ঝুঁকি কম থাকে আর tests ভাঙে না। পরে কোনো ব্যাংক Loan বা Savings চাইলে একটা লাইন বদলালেই আবার চালু হবে।
- Pitch-এ এটাও একটা পয়েন্ট: "আপনার ব্যাংক যেটা চায়, সেটাই চালু করবেন।"

## শেষে যাচাই
- `flutter test` চালাব। কিছু test "Prime NOW" লেখা খোঁজে, সেগুলো আপডেট করতে হবে।
- Simulator-এ চালিয়ে দেখব কোথাও "Prime NOW" রয়ে গেছে কিনা, আর লুকানো feature-গুলো সত্যিই দেখা যাচ্ছে না কিনা।

**আনুমানিক সময় ২ ঘণ্টা।** সবচেয়ে বেশি সময় যাবে ৩৩০টা string ঠিকমতো বদলাতে।

একটা সিদ্ধান্ত আপনার: ব্যাংকের নাম কী রাখব? আমার প্রস্তাব আপাতত **"Your Bank"**। আসল ব্যাংকের নাম আর রং জানা থাকলে সরাসরি সেটাই default করে দিতে পারি। "Your Bank" দিয়ে শুরু করব?

## User

but ami kintu full design change korbo.. tokhon kivabe  sync korba.. and design direction, flowshob e change hote pare..

### Claude

ঠিক আছে, full redesign হলে শুধু রং আর নাম বদলানোর আগের প্ল্যানটা যথেষ্ট না। ভালো খবর হলো, কোডটা এমনভাবে লেখা যে design পুরো বদলালেও আসল কাজের অংশটা রেখে দেওয়া যায়।

## কোডে কী রাখব আর কী বদলাব
আমি কোড দেখে নিশ্চিত হয়েছি যে প্রতিটা flow-এর logic আলাদা ফাইলে আছে এবং সেখানে কোনো UI কোড নেই। যেমন `transfer_flow.dart`, `bill_flow.dart`, `topup_flow.dart`।

| স্তর | উদাহরণ | কী হবে |
|---|---|---|
| **Logic ও data** | ধাপগুলো (who → amount → review → done), balance check, fee, OTP limit, bill fetch, operator detect | **রাখব।** এটাই "functionality"। |
| **Design system** | রং, font, spacing, button, card, input, sheet | **নতুন বানাব,** আপনার Figma থেকে। |
| **Screen UI** | প্রতিটা স্ক্রিনের layout | **নতুন করে বানাব,** নতুন design system দিয়ে। |

তাই design বদলালে শুধু UI-এর অংশ বদলাবে। Logic আবার লিখতে হবে না।

## Figma-র সাথে sync কীভাবে হবে
1. **Token আগে:** আপনি Figma-তে রং, font, spacing, radius variable হিসেবে রাখবেন। আমি সেগুলো কোডে token বানাব। পরে Figma-তে রং বদলালে আমি token আপডেট করব, পুরো অ্যাপে বদলে যাবে।
2. **Component দ্বিতীয়:** Button, Input, Card, List row, Amount keypad, Bottom sheet, Success screen। Figma আর কোডে একই নাম রাখলে মেলানো সহজ হবে।
3. **Screen শেষে:** আপনি প্রতিটা স্ক্রিনের Figma frame link দেবেন। আমি Figma connector দিয়ে layout আর মাপ পড়ে বানাব, তারপর simulator-এর screenshot দিয়ে মিলিয়ে দেখব।

Figma connector ঠিকমতো যুক্ত আছে কিনা, প্রথম link পেলে আমি যাচাই করব। না থাকলে `/mcp` থেকে একবার connect করতে হবে।

## Flow বদলালে কী হবে
- **ধাপের ক্রম বদলানো বা কোনো ধাপ বাদ দেওয়া:** logic ফাইলে ছোট পরিবর্তন।
- **নতুন ধাপ যোগ করা:** logic-এ একটা ধাপ আর তার জন্য একটা স্ক্রিন।
- **পুরো flow নতুনভাবে:** তবুও balance, fee, validation-এর মতো ব্যবসায়িক নিয়ম রেখে দেওয়া যাবে।

## নতুন ২ দিনের পরিকল্পনা: একসাথে কাজ
আপনি design করবেন, আমি build করব, সমান্তরালভাবে।

**দিন ১, সকাল**
- **আপনি:** design direction ঠিক করা, token ও মূল component, তারপর Dashboard ও Navigation design।
- **আমি:** নতুন branch, design-এর জন্য নিরপেক্ষ কাঠামো, logic আর UI আলাদা করা, `BrandConfig`, feature flag। এগুলো design-এর ওপর নির্ভর করে না।

**এরপর pipeline:** আপনি flow N+1 design করবেন, আমি তখন flow N build করব।

| ক্রম | Flow | কেন এই ক্রমে |
|---|---|---|
| ১ | Dashboard + Navigation + Menu | সবকিছু এটার ওপর দাঁড়ায় |
| ২ | Transfer | এখানে keypad, review, success-এর মতো shared component তৈরি হবে |
| ৩ | Scan & Pay | pitch-এ সবচেয়ে চোখে পড়ে |
| ৪ | Bill Payment | |
| ৫ | Recharge | ২ নম্বরের component আবার ব্যবহার হবে |
| ৬ | Add Money | ২ নম্বরের component আবার ব্যবহার হবে |

**দিন ২, বিকেল:** polish, demo data, demo script, rehearsal।

## দুটো নিয়ম, যাতে সময়ে শেষ হয়
- **Hand-off হলে design freeze:** কোনো flow আমাকে দেওয়ার পর বড় পরিবর্তন এলে তা polish list-এ যাবে, তখনই করা হবে না। নইলে ২ দিনে ৮টা flow শেষ হবে না।
- **Fallback:** কোনো flow-এর design সময়মতো না এলে সেটা পুরনো layout-এ থাকবে, কিন্তু নতুন রং আর font-এ। নতুন token পুরনো component-এও বসিয়ে দেব, তাই দেখতে অন্তত এক ধাঁচের লাগবে।

নতুন design কি Figma-তে শুরু হয়েছে, নাকি এখনো শুরু হয়নি?

## User

We are collecting the moodboards, not started the design yet.

### Claude

ঠিক আছে। তাহলে বাস্তবতা হলো, ২ দিনের মধ্যে design শূন্য থেকে শুরু হচ্ছে। ৮টা flow প্রথমে Figma-তে পুরোপুরি design করে তারপর build করার সময় নেই। তাই কাজের ধরন একটু বদলাতে হবে।

## আমার সুপারিশ: Figma-তে শুধু design language, বাকিটা সরাসরি কোডে
- **Figma-তে আপনি করবেন:** direction, token (রং, font, radius, spacing) এবং ২টা মূল স্ক্রিন, Dashboard আর Transfer-এর amount স্ক্রিন। এই ২টা স্ক্রিন থেকেই পুরো অ্যাপের ভাষা ঠিক হয়ে যাবে।
- **বাকি সব আমি সরাসরি কোডে বানাব,** ওই system মেনে।
- **Review simulator-এ হবে:** আপনি অ্যাপ চালিয়ে দেখবেন আর মন্তব্য দেবেন (redline), আমি ঠিক করব। Figma-র স্ক্রিন দেখার চেয়ে এটা দ্রুত, আর আসল অ্যাপে interaction-ও দেখা যায়।

## নতুন timeline
**দিন ১**

| সময় | আপনি | আমি |
|---|---|---|
| এখন থেকে প্রায় ৩ ঘণ্টা | moodboard শেষ করে **১টা direction বেছে নেওয়া** (৩টা নিয়ে বিতর্ক না) | design-এর ওপর নির্ভর করে না এমন কাজ: branch, logic আর UI আলাদা করা, `BrandConfig`, feature flag, navigation-এর কাঠামো, token-এর ফাঁকা কাঠামো |
| তারপর ১ ঘণ্টা | moodboard আমাকে দেবেন (ছবি বা link) | moodboard থেকে token প্রস্তাব বানিয়ে simulator-এ একটা **style tile** দেখাব (রং, font, button, card, input) |
| ৩০ মিনিট | style tile approve করা | |
| বিকেল থেকে | Figma-তে Dashboard আর Transfer amount স্ক্রিন | approve করা token থেকে component library |
| সন্ধ্যা | review | Dashboard আর Navigation build |

**দিন ২**
- **সকাল থেকে দুপুর:** আমি Transfer, Scan & Pay, Bill, Recharge, Add Money build করব। আপনি একটা করে simulator-এ review করবেন।
- **বিকেল:** polish, demo data, pitch script, rehearsal।

## Moodboard বাছাইয়ের সময় মাথায় রাখুন
এটা যেকোনো ব্যাংককে দেখানো হবে, তাই:
- **Neutral base আর ১টা brand রং।** ভিত্তি থাকবে সাদা, কালো আর ধূসরে। ব্যাংকের রং বসবে শুধু accent-এ। তাহলে যেকোনো ব্যাংকের রং বসালেই মানিয়ে যাবে।
- **বিশ্বাসযোগ্য অনুভূতি।** ব্যাংক চায় পরিষ্কার, শান্ত আর পরিণত চেহারা। খুব বেশি effect থাকলে "খেলনা" মনে হতে পারে।
- **লেখা পড়া সহজ রাখুন।** contrast ভালো, আর টাকার অঙ্ক বড় ও স্পষ্ট।
- **Prime NOW-এর liquid glass চেহারা** রাখবেন কিনা সচেতনভাবে ঠিক করুন। এটা অনেকটা Prime NOW-এর পরিচয়, আর generic অ্যাপে এটা না রাখাই হয়তো ভালো।

আপনি moodboard শেষ করার সময়টায় আমি branch, logic আর UI আলাদা করা, `BrandConfig` আর feature flag-এর কাজ শুরু করে দিতে পারি। এগুলো design যেটাই হোক কাজে লাগবে। শুরু করব?

## User

emni ami j list dilam, tate tumi ki mone koro, separate branch kore kore kaj kora valo hobe na...?? and jehutu ekhon kar app ta main e ase, amra main e hat na diye Selise Bank name ekta branch e shob merge korlam...eta thekei live korlam..??

### Claude

হ্যাঁ, আপনার ভাবনা ঠিক আছে। আমি শুধু কয়েকটা ছোট পরিবর্তনের পরামর্শ দেব।

## ১. `main` ছোঁব না, `selise-bank` branch হবে মূল base
এটা একদম ঠিক সিদ্ধান্ত।
- `main` = Prime NOW, যেমন আছে তেমনই থাকবে।
- `selise-bank` = নতুন generic অ্যাপের মূল branch। সব কাজ এখানে merge হবে, আর demo বা pitch build এখান থেকেই হবে।
- Branch-এর নামে space রাখা যায় না, তাই নাম হবে `selise-bank`।

## ২. প্রতিটা flow-এর জন্য আলাদা branch: হ্যাঁ, তবে দুটো শর্তে
**শর্ত ১: ভিত্তির কাজ সরাসরি `selise-bank`-এ, আলাদা branch-এ না।**
Token, component, `BrandConfig`, feature flag আর navigation সব flow ব্যবহার করে। এগুলো আলাদা branch-এ থাকলে প্রতিটা flow branch-এ বারবার conflict হবে। তাই এগুলো আগে `selise-bank`-এ বসবে, তারপর flow branch তৈরি হবে।

**শর্ত ২: Flow branch অল্প সময়ের জন্য, একই দিনে merge।**
Flow-গুলো আলাদা folder-এ আছে (`features/transfer`, `features/bills`, `features/topup`…), তাই এদের মধ্যে conflict কম হবে। কিন্তু কোনো branch এক দিনের বেশি পড়ে থাকলে ঝামেলা বাড়বে।

```
main                      ← Prime NOW (ছোঁব না)
 └─ selise-bank           ← ভিত্তি + সব merge, demo build এখান থেকে
     ├─ feat/dashboard-nav
     ├─ feat/transfer
     ├─ feat/scan-pay
     ├─ feat/bill-pay
     ├─ feat/recharge
     └─ feat/add-money
```

**একটা কারিগরি বিষয়:** flow branch-এর নাম `selise-bank/transfer` রাখা যাবে না। `selise-bank` নামে branch থাকলে git তার নিচে `/` দিয়ে আরেকটা branch বানাতে দেয় না। তাই `feat/` ব্যবহার করছি।

## ৩. প্রতিটা merge-এর পরে "সবসময় চালানো যায়" নিয়ম
- Branch merge করার আগে: `flutter test` পাস করতে হবে, আর simulator-এ ওই flow-এর happy path চালিয়ে দেখতে হবে।
- এতে `selise-bank` যেকোনো সময় demo-ready থাকবে। দিন ২-এর শেষে হঠাৎ কিছু ভেঙে গেলেও আগের ঠিকঠাক অবস্থা হাতে থাকবে।
- Pitch-এর আগে একটা tag দেব, যেমন `pitch-v1`। শেষ মুহূর্তের কোনো পরিবর্তন সমস্যা করলে এক কমান্ডে ওই অবস্থায় ফিরে যাওয়া যাবে।

## ৪. "Live" মানে কী, সেটা পরিষ্কার করা দরকার
- **Pitch-এর জন্য:** simulator, অথবা iPhone-এ TestFlight বা সরাসরি install। এর জন্য `selise-bank` থেকে build করলেই হবে।
- **App Store বা প্রকৃত production:** এর জন্য আলাদা bundle ID, signing আর review লাগবে। ২ দিনে এটা সম্ভব না, আর pitch-এর জন্য দরকারও নেই।

## ৫. দীর্ঘমেয়াদে
এই অ্যাপ যদি সত্যিই আলাদা product হয়ে যায়, Prime NOW থেকে অনেক দূরে সরে যাবে। তখন পরে এটাকে আলাদা repo-তে সরানো ভালো হবে। এখন ২ দিনের জন্য branch-ই যথেষ্ট।

## এখনকার অবস্থা
- `main`-এ `pubspec.lock` বদলে আছে, কিন্তু commit হয়নি। এটা `flutter pub get` চালানোর ফল।
- আমি এটা `selise-bank` branch-এ নিয়ে commit করব, `main`-এ না।

আমি কি এখন `selise-bank` branch বানিয়ে ভিত্তির কাজ (`BrandConfig`, feature flag, logic আর UI আলাদা করা) শুরু করব? GitHub-এ push করব শুধু আপনি বললে।

## User

হ্যাঁ, selise-bank branch বানিয়ে শুরু করো

### Claude

Exploring how the dashboard decides which apps to show — found a central `fits()` gate I can hook the feature flags into. Continuing.

### Claude

I'm building the `BrandConfig` now. I've mapped every place that uses the Prime NOW name and logo (about 190 strings in the code, plus 11 logo spots).

### Claude

The logo is now drawn from the brand settings in code instead of the old Prime NOW image files. Next I'm fixing imports, then I'll swap the text strings.

### Claude

I made a mistake: I ran the code formatter on the whole `lib` folder, and it reformatted 117 files. I'll revert that and redo only my own changes so the diff stays clean.

### Claude

Most of the names are swapped now. I'm fixing places where the code needs fixed values that can't contain the brand name. The strings have to be computed when the app runs.

### Claude

I'm running the test suite to compare failures before and after my changes. The golden tests write diff images into tracked files, which blocked restoring my stash, so I'm cleaning those up first.

### Claude

84 tests now fail that passed before. Almost all of them look for the literal text "Prime NOW" or "Prime Bank" on screen. I'm updating the tests to use the brand names the same way.

### Claude

Down to 19. I'm checking each remaining failure.

### Claude

I'm fixing the bank list. In the generic app, the bank and the app have the same name, so "Demo Bank" showed twice in the bank picker. Now it shows once, with the brand logo.

### Claude

The new tests pass. Next I'm running the app on the iOS Simulator to check it visually.

### Claude

The iOS build is running. Meanwhile I'm adding a brand picker to Settings so the pitch can show a live brand switch. First I'll look at how the skin picker is built.

### Claude

The app is running. I'll restart it so it includes the brand picker I just added.

### Claude

The app is rebuilding with the brand picker. I'll check it on the simulator as soon as it's up.

## User

<task-notification>
<task-id>blbab22pf</task-id>
<tool-use-id>toolu_01QKEMfV7pGLMFnR9UdVgZoT</tool-use-id>
<output-file>/private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/tasks/blbab22pf.output</output-file>
<status>completed</status>
<summary>Monitor "Wait for iOS rebuild" stream ended</summary>
<event>A Dart VM Service on iPhone 17 Pro is available at: http://127.0.0.1:62320/EGB7Sw7syN8=/
The Flutter DevTools debugger and profiler on iPhone 17 Pro is available at: http://127.0.0.1:62320/EGB7Sw7syN8=/devtools/?uri=ws://127.0.0.1:62320/EGB7Sw7syN8=/ws</event>
If this event is something the user would act on now, send a PushNotification. Routine or benign output doesn't need one.
</task-notification>

### Claude

The welcome screen now shows "Welcome to Demo Bank" with the new logo and the blue colour family. Next I'll check the Home screen.

### Claude

932 tests pass: the earlier 925 plus my 7 new ones. The same 12 tests that already failed before my changes still fail. I'm restarting the app to check the dock and the brand picker.

### Claude

The app is rebuilding. After it's up I'll check the dock and the Settings brand picker, then commit.

## User

<task-notification>
<task-id>bmd24l24q</task-id>
<tool-use-id>toolu_01MZif6d1CQKkYkMuyLB6a9r</tool-use-id>
<output-file>/private/tmp/claude-501/-Users-rahat-SeliseBank/249fc21d-352d-4797-966a-279db5e1febe/tasks/bmd24l24q.output</output-file>
<status>completed</status>
<summary>Monitor "Wait for iOS rebuild" stream ended</summary>
<event>A Dart VM Service on iPhone 17 Pro is available at: http://127.0.0.1:62504/dVa3ZFnMvmQ=/
The Flutter DevTools debugger and profiler on iPhone 17 Pro is available at: http://127.0.0.1:62504/dVa3ZFnMvmQ=/devtools/?uri=ws://127.0.0.1:62504/dVa3ZFnMvmQ=/ws</event>
If this event is something the user would act on now, send a PushNotification. Routine or benign output doesn't need one.
</task-notification>

### Claude

The dock now shows "Assistant" with the brand mark, and the tile reads "All Apps". Next I'll check the brand picker in Settings.

### Claude

Preferences shows the Blue skin. The skin picker is inside Preferences, so I'll open it.

### Claude

The brand picker shows up. Next I'll switch to Rose Bank and check that the whole app follows.

### Claude

Switching brands live works: Rose Bank turned the whole app pink and showed a "Now Rose Bank" toast. I'll switch back to Demo Bank and commit.

### Claude

The commit picked up new golden-test failure images from `test/failures/` (pixel-diff artifacts). They don't belong in the commit, so I'm removing them and amending. Nothing has been pushed yet.

### Claude

`selise-bank` branch-এ foundation-এর কাজ শেষ এবং commit হয়েছে। আমি simulator-এ চালিয়ে দেখেছি, সব ঠিকমতো কাজ করছে।

**১. এখন ব্যাংকের পরিচয় এক জায়গায়: `lib/brand/brand_config.dart`**
- এখানে নাম, আইনি নাম, হটলাইন, লোগোর রং আর default রং রাখা আছে।
- Default হলো **Demo Bank**। সাথে দুটো sample ব্যাংক আছে, **Emerald Bank** আর **Rose Bank**।
- **Settings → Preferences → Bank** থেকে ট্যাপ করলে পুরো অ্যাপ সাথে সাথে অন্য ব্যাংক হয়ে যায়। Rose Bank বেছে নিলে অ্যাপ গোলাপি হয়ে যায় আর "Now Rose Bank" দেখায়। এটা pitch-এ দেখানোর মতো।

**২. পুরনো branding সরানো হয়েছে**
- কোডে "Prime NOW" আর "Prime Bank" আর কোথাও নেই।
- নতুন neutral লোগো কোডে আঁকা হয়, তাই ব্যাংকের রং বদলালে লোগোর রংও বদলায়।
- "NOW Buddy" এখন **Assistant**, আর "App NOW" এখন **All Apps**।
- iOS, Android আর web-এ অ্যাপের নাম এখন "Demo Bank"।

**৩. Feature flag: `lib/brand/feature_flags.dart`**
- Home-এ এখন শুধু Transfer, Pay, Top Up, Add Money, Scan, My QR, History, Settings আর All Apps দেখা যায়।
- Family, Loan, Savings, Wealth-এর মতো feature কোডে রয়ে গেছে, শুধু লুকানো। এক লাইন বদলালেই আবার চালু হবে।

**Tests:** 932টা pass করছে, যার মধ্যে ৭টা নতুন test, brand আর flag-এর জন্য। ১২টা test fail করে, তবে সেগুলো আমার পরিবর্তনের আগেও fail করত। এগুলো golden (ছবি মেলানো) আর wealth test, এই Flutter version-এ আগে থেকেই ভাঙা।

**যা জেনে রাখা দরকার**
- যেসব জায়গায় কোডে স্থির মান লাগে, সেখানে ৩৮টা নাম default ব্যাংকের নামেই থাকে। যেমন ব্যাংক তালিকা আর কিছু নমুনা ডেটা। Live switch করলে এগুলো বদলায় না। Default brand বদলালে বদলাবে।
- ব্যাংক আর অ্যাপের নাম একই হওয়ায় "Which bank?" তালিকায় ব্যাংকটা দুবার আসছিল। এখন একবার আসে, ব্যাংকের লোগো সহ।
- Settings, account sheet-এর মতো কিছু জায়গা থেকে লুকানো feature-এ এখনো যাওয়া যায়। Navigation redesign-এর সময় এগুলো বন্ধ করব।
- QR deep link-এর `primenow://` scheme আগের মতোই আছে, যাতে নমুনা QR কাজ করে।
- একটা ভুল ঠিক করেছি: commit-এ ভুল করে golden test-এর ৩২টা diff ছবি ঢুকে গিয়েছিল। আমি সেগুলো সরিয়ে commit আবার বানিয়েছি।

`selise-bank` branch কি এখন GitHub-এ push করব, নাকি পরে?

## User

Not yet

### Claude

ঠিক আছে, এখন push করছি না। Commit শুধু আপনার কম্পিউটারে `selise-bank` branch-এ থাকবে। আপনি বললে তখন push করব।

এরপর moodboard আর design direction ঠিক হলে আমাকে দিন। আমি সেখান থেকে design-এর token আর একটা style tile বানাব।

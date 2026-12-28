# Calm Probe checklist

This takes about 25 minutes. Calm Probe is a test app, not the browser. It shows what will work in Calm on your Mac.

Two rules:

- Use only made-up logins, and a new Bramble vault that you make for this test.
- Your results are yours. Don't post them on GitHub, because this project is public.

Your Mac asks for Touch ID each time a passkey or saved password is used, and each time you open Bramble while it's unlocked. If Touch ID can't be used, it asks for your Mac's password.

If something doesn't match what's written here, note what you saw and carry on.

## Install

**1. Install version A.**

1. If you have an earlier Calm Probe, quit it with ⌘Q.
2. Download `CalmProbe-A.zip` from the [releases page](https://github.com/BakedToken/calm/releases) and open it.
3. Drag CalmProbe to Applications, replacing any earlier one, then open it from there. Your Mac will block it, because it isn't registered with Apple.
4. Go to System Settings > Privacy & Security, scroll down, and click Open Anyway.

- Did it open?

## Passkeys (the test that matters most)

**2. Make a test vault.**
If you made one in an earlier Calm Probe, it's still there, so go to step 4.

1. Click Bramble at the top right, then "Create your vault". A separate Bramble window opens. Don't choose "Join from another device" or "Restore or import", because those bring in a real vault.
2. Type a made-up password of at least 8 characters, twice. You'll need it again, so write it down.
3. Bramble shows an emergency code. You don't need it for this test, and its Download button doesn't work in this app. Click "I've saved it, continue".
4. When it says you can close the tab, close that window.

- Did it work?

**3. Turn on passkeys.**

1. Click Bramble again. It's unlocked now, so your Mac asks for Touch ID first. Then click the gear.
2. In General, find Passkeys and turn on "Use Bramble for passkeys".

- Did it stay on?

**4. Create and use a passkey.**

1. Click Open passkey test site.
2. Type a made-up name and click Register. Bramble shows a small card in the page that asks "Save a passkey?". Click Save passkey, then touch the sensor.
3. Click Authenticate. On Bramble's card, click Use passkey, then touch the sensor.
4. Click Authenticate and Use passkey again, but this time cancel Touch ID.

- Did Register work?
- Did Authenticate work?
- Did Touch ID appear every time?
- After you cancelled, did the site refuse to sign you in?
- If not, what did the site or Bramble say?

**5. Use it again after a restart.**

1. Quit Calm Probe with ⌘Q and open it again.
2. The site remembers your made-up name. Click Authenticate. Bramble's card now says "Unlock & Use". Click it, type your vault password, then touch the sensor.

- Did it ask for both?
- Did it work?

**6. Change your mind halfway.**

1. Click Open passkey test site.
2. Click Bramble, then the padlock, to lock the vault. Click the page to close Bramble.
3. Click Authenticate, then click Unlock & Use on Bramble's card.
4. When Bramble asks for your password, don't type it. Click the page instead, and Bramble closes.
5. Wait up to 3 minutes. The site should show an error.

- Did it show an error, or keep waiting?

## Passwords

**7. Save and fill a password.**

1. Click Open login test page. Type a made-up username and password and click Sign in.
2. Bramble should offer to save them. It's still locked, so it'll ask for your vault password. If it doesn't offer, add the login in Bramble yourself, for the website `probe.test`.
3. Click Open login test page again. Click the small round Bramble mark in the username box, then click the login. Touch the sensor.
4. Do the same once more, but cancel Touch ID.

- Did Bramble offer to save?
- Did it fill them in after Touch ID?
- After you cancelled, did the boxes stay empty?

**8. Look for Apple Passwords.**
On the same page, right-click the password box. Look for AutoFill, then Passwords.

- Is it there? If so, does it open?

## The Mac itself

**9. Notifications.**
Click Send a test notification. If your Mac asks, allow it.

- Did "Time to lock in again" appear in the corner of the screen?
- What does the text under the button say?

**10. Encrypted lookups.**
This changes a setting for your whole Mac, and you can undo it in step 12. If this Mac belongs to a school or an employer, skip it.

1. Click Check lookups and note the answer.
2. Click Save lookup settings file, then double-click the saved file.
3. Go to System Settings > General > Device Management and approve "Calm Probe lookups".
4. Wait a minute, then click Check lookups again. If it doesn't say "Encrypted", wait another minute and try once more.

- What did it say before?
- Did your Mac let you approve the file?
- What did it say after?

**11. Permissions after an update.**

1. Click Open microphone test page, then Use the microphone, and allow it when your Mac asks.
2. Quit Calm Probe. Download `CalmProbe-B.zip`, open it, and drag it to Applications, replacing version A.
3. Open it. If your Mac blocks it, allow it as in step 1.
4. Use the microphone test page again.

- Did your Mac block version B as well?
- Did it ask for the microphone again?
- Is your test vault still in Bramble?

## Clean up

**12. Remove the test.**

- If you don't want encrypted lookups, go to System Settings > General > Device Management, select Calm Probe lookups, and remove it.
- Move CalmProbe from Applications to the Bin, along with the lookup settings file you saved.
- Your test vault stays in your Library folder, with nothing real in it. You can leave it there.

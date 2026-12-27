# Calm Probe checklist

This takes about 20 minutes. Calm Probe is a test app, not the browser. It shows what will work in Calm on your Mac.

Two rules:

- Use only made-up logins, and a new Bramble vault that you make for this test.
- Your results are yours. Don't post them on GitHub, because this project is public.

If something doesn't match what's written here, note what you saw and carry on.

## Install

**1. Install version A.**
Download `CalmProbe-A.zip` from the [releases page](https://github.com/BakedToken/calm/releases), open it, and drag CalmProbe to Applications. Open it. Your Mac will block it, because it isn't registered with Apple. Go to System Settings > Privacy & Security, scroll down, and click Open Anyway.

- Did it open?

## Passkeys (the test that matters most)

**2. Make a test vault.**
Click Bramble at the top right, then "Create your vault", and use a made-up password. Don't choose "Join from another device" or "Restore or import", because those bring in a real vault.

- Did it work?

**3. Turn on passkeys.**
In Bramble, open Settings > General. Under Passkeys, turn on "Use Bramble for passkeys".

- Did it stay on?

**4. Create and use a passkey.**
Click Open passkey test site. Type a made-up name and click Register. Bramble should ask to save a passkey. Then click Authenticate.

- Did Register work?
- Did Authenticate work?
- If not, what did the site or Bramble say?

**5. Use it again after a restart.**
Quit Calm Probe with ⌘Q and open it again. Type the same name and click Authenticate. Bramble will ask for your vault password.

- Did it work?

**6. Change your mind halfway.**
Lock Bramble. On the test site, click Authenticate, then close Bramble's window without typing the password. The site should show an error. This can take up to 3 minutes.

- Did it show an error, or keep waiting?

## Passwords

**7. Save and fill a password.**
Click Open login test page. Type a made-up username and password and click Sign in. If Bramble doesn't offer to save them, add them in Bramble yourself, for the website `probe.test`. Click Open login test page again and let Bramble fill them in.

- Did Bramble offer to save?
- Did it fill them in?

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

Click Check lookups and note the answer. Click Save lookup settings file, then double-click the saved file. Go to System Settings > General > Device Management and approve "Calm Probe lookups". Wait a minute, then click Check lookups again. If it says "Couldn't check", wait another minute and try once more.

- What did it say before?
- Did your Mac let you approve the file?
- What did it say after?

**11. Permissions after an update.**
Click Open microphone test page, then Use the microphone, and allow it when your Mac asks. Quit Calm Probe. Download `CalmProbe-B.zip`, open it, and drag it to Applications, replacing version A. Open it, and use the microphone test page again.

- Did your Mac block version B as well?
- Did it ask for the microphone again?
- Is your test vault still in Bramble?

## Clean up

**12. Remove everything.**

- If you don't want encrypted lookups, go to System Settings > General > Device Management, select Calm Probe lookups, and remove it.
- Move CalmProbe from Applications to the Bin.

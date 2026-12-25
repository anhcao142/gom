# Gom

Gom is a small macOS menu bar app that does three things: it shows the power of your charger and battery, keeps
your Mac awake, and keeps a history of what you copy. What you copy stays on your Mac.

## The menu bar item

- The item shows the power in watts. It has a solid background while Gom keeps your Mac awake.
- With a charger, the top number is what the charger can give and the bottom number is what goes into the
  battery. `65W` over `+19W` means a 65 W charger, with 19 W charging the battery. A minus means that the
  battery is being used.
- Without a charger, there is one larger number, such as `−12W`.
- On a Mac without a battery, it shows `Gom`.

The numbers change every 5 seconds, and at once when you plug in or unplug the charger.

## Keep awake

Choose **Indefinitely**, or a time under **Minutes** or **Hours**. The display stays on, and your Mac does not go
to sleep by itself. The top of the menu shows the time that is left and when the session ends. Choose another
time to replace the session, or **Stop** to end it. Quitting Gom ends it too.

You hear a short sound when a session starts, and another one when its time is up.

Your Mac still sleeps when you close the lid or choose Sleep. If the end time passes while it sleeps, the
session is over when it wakes.

## Clipboard history

Gom keeps the text, links and images you copy. Press **Control-Option-V**, or choose **Search clipboard…** in the
menu, to find something you copied before.

- Type to search. The arrow keys move, Return copies the entry, and Esc closes the window. A click on an entry
  copies it too.
- Gom only puts the entry on the clipboard. You paste it yourself.
- Marks and capital letters do not matter: "hop" finds "Họp" and "duong" finds "Đường".
- With several words, all of them must be in the text, in any order.
- The newest entries come first, and the list shows up to 200. Copying the same thing again moves it to the top.
- An entry is deleted 30 days after you last copied it.
- You hear a quiet sound each time Gom saves what you copied.

Gom does not keep copied files, anything over 20 MB, or content that an app marks as concealed, transient or
auto-generated. Many password managers mark passwords this way, but not every app does.

Choose **Pause clipboard** before you copy something private. What you copy during the pause is never saved. The
pause ends when you choose it again, or when Gom restarts.

## Privacy

Gom goes online only when you choose **Check for Updates…**, and it never sends what you copy. The history is in
`Library/Application Support/Gom`, in a folder that only your user account can open. It is not encrypted by Gom,
and a backup of your Mac can hold a copy of it.

## Permissions

macOS asks for one permission: to read what you copy in other apps. The question comes the first time you copy
something while Gom is open. After that, the menu has **Allow clipboard access…**, which opens System Settings >
Privacy & Security > Paste from Other Apps. Allow Gom there, and it saves what you copy from then on. Until you
do, Gom does not read the clipboard, so macOS does not ask at every copy.

The watts, keep awake and the shortcut need no permission.

## Updates

Choose **Check for Updates…** in the menu. Gom downloads the latest release from GitHub, checks that it is signed
with the Gom certificate, and asks before it replaces itself and restarts. It never goes online unless you choose
this item. A restart ends keep awake, as quitting does.

The system log gets a line for each check, each update and the reason when one fails. To read it, run:

```sh
log show --last 1h --predicate 'subsystem == "io.github.anhcao142.gom"'
```

Releases are built for Apple silicon. They are signed with the same certificate, so macOS keeps the clipboard
permission after an update. An app that you built without the certificate may lose it after its first update.

## Build and install

You need macOS 26 or later and Xcode 26 or later.

1. Run `scripts/bundle.sh`. It builds `build/Gom.app`.
2. Copy `build/Gom.app` to `/Applications` and open it.
3. To open Gom by itself when you log in, choose **Start at login** in the menu.

Without the release certificate in your keychain, the script signs the app ad hoc, so macOS may treat a rebuilt copy
as a different app and ask for clipboard access again.

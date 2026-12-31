# CrownFall changelog

## 0.7.0 (31 Dec 2026)

Raid teams, and a fix for Guests. Both come from your comments on CurseForge, so thank you.

*Before you update:*

- *0.7.0 works with 0.5.0 through 0.6.1, so your raid doesn't have to update at the same time.*
- *A Guest who doesn't get the Need or Pass window needs 0.7.0 themselves. The fix is on their side.*
- *If you use raid teams, have every officer update. Until they do, they still see everyone on the Lists. If a guild
  master on an older version trims the Log, you'll need to make the teams again. Lists and spots are kept.*

New:

- **Raid teams, if you have more than one.** On the List Sets page, press Raid teams to make a team and pick who's on
  it. Then give a List Set its team with Raid team, and its Lists only show that team. If you don't make any teams,
  nothing changes.
- **Need for someone who didn't answer.** If someone with CrownFall misses the call and says Need in raid chat, the
  Loot Master can press Need beside their name. Their own window says it counted. If you call again and they answer,
  their own answer is the one that counts.
- **Alts show as the character who's there.** When someone raids on an alt, the Lists, the bids and the winner message
  use that character's name and class. The Log still uses the main's name.

How raid teams work:

- **Everyone else keeps their spot.** The Filter shows them again whenever you want.
- **Someone can be on more than one team,** with their own spots for each. An alt can be on one team while the main is
  on the other.
- **Helping out for a night just works.** Someone from another team shows up on the Lists as usual, with a Not on team
  tag.
- **The rest goes by the team too.** That's Attendance, Copy for Discord and missed weeks. Someone new to a team
  starts with no missed weeks.
- **New List Set can start from a raid team.**
- **Any officer can make and change teams.** The Log shows who did.

Fixed:

- **Guests with their own guild get Need or Pass.** If a Guest's own guild used CrownFall too, their copy ignored your
  calls. Now they're asked like everyone else.
- **CrownFall no longer calls a second team's List Set finished.** It used to suggest archiving the first List Set
  once a copy with the same people had a Raid. Now it waits until 3 raid weeks go by without one.

Changed:

- **Copy for Discord uses real Positions.** The numbers match the ones in the window, so they skip anyone left out.
- **Move up and Move down count the Players you can see.** Before, someone hidden by the Filter could use up a place.
- **Clearer words.** New List says to make a new List Set for a second raid team, and Remove names every List the
  Player would be removed from.

## 0.6.1 (30 Dec 2026)

Thank you to the player on CurseForge who told us about this one.

*Before you update:*

- *0.6.1 works with 0.5.0, 0.5.1 and 0.6.0, so your raid doesn't have to update at the same time.*
- *If you link an alt who had their own spots, have every officer update. Until they do, they still see the alt's
  old spots, and a new member they roll in can be one spot off on their screen. It all matches once they update.*

Fixed:

- **Linking alts who are already on your Lists.** CrownFall used to refuse any alt who had their own spots, and there
  was no good way around it. Now you can link them. It shows which spots the alt has and asks you first, then they
  count as their main.

How it works:

- **The main keeps their spots, and the alt's own spots are removed.** If the main isn't on one of the alt's List Sets
  yet, they take the alt's spots there instead.
- **One officer is enough, and everyone can see it.** The Log lists every spot that was removed, in orange, and marks
  it Worth a look. An officer can press Undo there to bring the spots back.
- **Raids the alt came to count for the main.** They won't get a missed week for a week they raided on that alt.
- **Not during a Raid.** If a Raid is running on one of the alt's List Sets, link them once it ends.

## 0.6.0 (29 Dec 2026)

Most of this update comes from your feedback on CurseForge. Thank you, and keep it coming.

*Before you update:*

- *0.6.0 works with 0.5.0 and 0.5.1, so your raid doesn't have to update at the same time.*
- *If your officers rename or delete a List, or change a List Set's raid, have every officer update. Until they do,
  they still see a deleted List and the old raid. Everyone's Positions stay the same either way.*

New:

- **Open CrownFall in combat.** Type /cf or click the minimap button or the crown any time, even during a boss fight.
  You can look at your Lists, the Log and everything else. Buttons that change something are gray until combat ends.
- **One List Set for all your raids.** When you make a List Set, you can now pick All raids instead of one raid. If a
  raid also has its own List Set, starting a Raid there still picks that one.
- **Change a List Set's raid.** Go to List Sets and press Change raid. Any officer can move a List Set to another
  raid, or to All raids. Its Lists, Positions and history stay as they are.
- **Rename, delete and restore Lists.** Press Edit List at the bottom of the Lists tab. Deleting a List keeps
  everyone's Positions on it, so an officer can restore it later. You can't do this while a Raid is running on that
  List Set.
- **Call an item on another List.** If nobody says Need, the Loot Master can press Call on another List and pick one,
  like Off-spec. Everyone Present is asked again. It's only for that item that night, so next time the item starts on
  its usual List.
- **See who's bidding on every item.** Turn on Show who's bidding during every call in Settings, on the Player tab.
  The bid window then opens even for items you can't use, stays open after you answer, and shows how it ended. It's
  off by default.
- **Post boss loot in raid chat.** The Loot Master can press Post loot to list what dropped. To do it automatically
  for every boss, turn on Post boss loot in raid chat for me in Settings, on the Player tab. It's off by default.

Changed:

- **An item's List is locked once you've called it.** Before, picking another List after the call also changed where
  that item starts next time. Now you use Call on another List, which doesn't.
- **Clearer wording when you make a List.** It now says you can leave the kinds of items unchecked for a List like
  Off-spec, and still call any item on it.

## 0.5.1 (28 Dec 2026)

New:

- **Pick a List for any item.** Some items end up on the wrong List, like Head of Onyxia, which is a quest item. Go to
  Settings, then Loot, enter the item's ID or link, or drag it in, and press Send to a List. Every item you've set is
  listed there, and you can change or remove it any time.
- **Your place among the classes that can use a tier token.** The Need or Pass window now shows both, like "You're
  45th, 7th among this item's classes."

Changed:

- **CrownFall tells you when it remembers an item's List.** If you pick a different List for an item during a raid, it
  goes there next time too. It always did, but nothing said so. Now you'll see it in chat.

Fixed:

- **Rogues and one-handed axes.** Rogues can use them in Forever, but CrownFall passed for them. They're asked now.
  Each Rogue needs this update.
- **Druids and polearms.** The same problem and the same fix, so each Druid needs this update too.

## 0.5.0 (28 Dec 2026)

This update is all about syncing. Everyone in the guild should now see the same Lists, even after someone misses a
raid or the guild master erases everything and starts over.

*Before you update:*

- *Update whenever you like. 0.5.0 works with 0.4.2, so your raid doesn't have to update at the same time.*
- *If someone is stuck on old Lists, have them update, then log in while an officer who also has 0.5.0 is online. It
  fixes itself.*
- *To see if an officer is stuck on an older version, look at Officer sync in Settings. It says Missed an erase or
  trim next to their name.*

New:

- **Officers can accept or skip an erase.** If your guild erased its Lists or trimmed the Log and nobody online can
  confirm it, officers now see it at the top of the Log page, along with who signed off. Press Accept the erase or
  Skip it. If you do nothing, it waits until an officer who has it logs in.
- **Import warning.** CrownFall now warns you if the string you're importing would erase your current Lists.
- **Chat message when your Lists are replaced.** If your guild erased everything while you were offline, you'll see a
  message in chat explaining why your old Lists are gone.
- **Update reminder.** When an officer has a newer version of CrownFall, the bottom of the window tells you until you
  update. Before, it was only a chat message that was easy to miss.
- **Sync log for bug reports.** If something didn't reach everyone, go to Settings, then Export, and press Copy the
  sync log. It lists what was sent and when, but not what was in it. You can also type /cf messages to watch it live
  in chat.

Changed:

- **Much faster sync for new installs.** It takes fewer messages, and officers who are online now share the work. One
  officer on 0.5.0 already helps, and more make it faster.
- **Clearer list of changes waiting for an officer.** You now see the date and time of each one, eight at a time.
  Anything you skip stays out, unless another officer has it.
- **Simpler wording.** Many buttons and messages now use plainer words. For example, Officers' copies in Settings is
  now Officer sync, and Take off this List Set is now Remove from this List Set.
- **An erase won't interrupt your call for bids.** It waits until you've awarded the item, or a few minutes at most.
- **Stricter checks.** CrownFall checks more carefully who made a change and who signed off on an erase.

Fixed:

- **Old Lists that wouldn't go away.** If you were offline when the guild master erased everything, you could keep the
  old Lists forever while CrownFall said you were up to date. They now clear when an officer who has the erase is
  online, or five raiders who have it. Trimming the Log had the same problem.
- **Missing changes after a missed raid.** You could be stuck on old Lists until the officer who made the changes was
  online. Now any officer who has them can send them to you. The same goes for sign-offs.
- **Late Needs.** If your game was busy syncing someone else, your Need could show up half a minute late or miss the
  call. Calls for bids and Awards could be late too. They now go out right away.
- **Slow updates on busy nights.** An officer's changes could take minutes to reach everyone while they were syncing
  someone. It now usually takes seconds.
- **Missing changes right after logging in.** If you logged in while someone else was syncing, you could miss part of
  it.
- **Sync stopping halfway.** If the person syncing you went into combat or logged off, you could be left behind. It
  now tries again within a minute or two.
- **Saying "Up to date" when you weren't.** If you were missing a change from days ago, CrownFall could take a long
  time to notice, or never did. It now catches this and fixes it within a few minutes.
- **Too many messages after a boss fight.** If someone logged in during a fight, the whole raid could try to sync them
  at once when it ended.
- **New officers not showing as officers.** If someone was promoted while you were online, you had to log in again for
  CrownFall to notice. It now takes about a minute.
- **Stutter while syncing.** Getting a lot of changes at once could freeze the game for a few seconds.
- **Switching guilds.** CrownFall could keep counting officers from your old guild until you logged in again.
- **Log page not opening.** One damaged entry could stop the whole page from loading.
- **Officer Tasks opening the wrong page.** The task about two changes made at the same time now opens the Log, where
  the details are.

## 0.4.2 (10 Dec 2026)

Tier tokens say which classes they're for, and a raider whose class can't use one passes by themselves, even when
their game hadn't loaded the token yet.

Fixed:

- **Tier tokens nobody had seen yet.** When a token dropped that a raider's game hadn't loaded yet, CrownFall couldn't
  tell which classes it was for, so it asked everyone. Now it waits a moment for the token, then passes for you if
  your class can't use it. If the token takes longer than that, you're asked as before, and it still passes for you
  once the token loads if you haven't answered yet.

Changed:

- **The line under a token's name.** It now says which classes the token is for, like "Tier token: Warrior, Shaman,
  Warlock", in the Need or Pass window and on the item's card. It used to say something like "Junk".

## 0.4.1 (10 Dec 2026)

The countdown in the Loot Master's call box stays on one line.

Fixed:

- **The countdown in the call box.** A second after a call opened, the Loot Master's countdown switched to longer
  words that spilled onto three lines over the line below, in the main window and in the popped-out bid panel. It now
  says "55 seconds left" on one line all the way down.

## 0.4.0 (10 Dec 2026)

The Loot Master can pop the bid panel out, sees the last 3 Suicides with an Undo beside each, and says why when an
Award skips the top bidder. The Log shows who said Need and where they stood, and a call no longer closes the moment
it opens.

*Heads up:*

- *The Need or Pass window goes away as soon as you press Need or Pass. Show Need or Pass, in the main window or the
  mini panel, brings it back if you want to change your answer.*
- *Giving an item to someone other than the top bidder now asks why. Award waits until you say, and raiders can read
  the reason in the Log. Loot council items don't ask.*
- *Award Without Suicide needs a few words after Passed or Sharded, like "Nobody needed it".*
- *The Winner line box after an Award is now Last 3 Suicides. Copy a winner line from the small icon beside it.*
- *A raider sees the item's full name, like "of the Bear", only when the Loot Master has 0.4.0.*
- *A copy on 0.3.2 or older says its version only when it logs in, reloads or joins the group. After you reload, its
  Player may show No CrownFall on Attendance until they do one of those.*

New:

- **Pop out bids.** The Loot Master can move the bid panel into a window of its own, from Pop out bids on the Raid bar
  or the new icon in the mini panel. Drag its title bar to move it and its corner to make it taller or shorter. It
  remembers where you left it and how tall it was. Its X, Put bids back or the icon puts it back in the main window.
  While it's out, the Lists take the whole main window. It stays out for your next Raid until you put it back.
- **Last 3 Suicides.** In place of the Winner line, the Loot Master sees the Raid's last 3 Awards, newest first and
  numbered, each with who got it and on which List. Each has its own Undo and a copy icon for its winner line. An Undo
  that can't go yet is greyed, and hovering it says why. The X hides the box until the next Award.
- **Who said Need, in the Log.** Under an Award, a link like "3 said Need" opens who said Need in Position order. Each
  shows the Position they had just before the Award, whether they were Present, on the Waitlist or Absent, and who
  won. Then come who passed, who passed automatically, who has no CrownFall and who didn't answer. An Award marked
  Worth a look opens by itself. Award Without Suicide and Reset bids show who said Need too, and the export's answers
  include each Need's Position.
- **A reason for passing over the top bidder.** Awarding to someone else asks why, and the Award waits for an answer.
  The reason shows in the Log and in the Award's Worth a look mark.
- **The Waitlist gets its own section.** During a Raid, the Lists show the Waitlist under everyone else, under a
  Waitlist heading. Each keeps their real Position.
- **Given to fills in names.** In Award Without Suicide, Given to fills in the name of someone in the raid as you
  type.
- **Who has CrownFall.** Officers see it on Attendance. A Present Player in the group shows No CrownFall when their
  game hasn't answered. One whose CrownFall is behind the newest one heard shows which they have, like "CrownFall
  0.3.2, older than 0.4.0". A line at the top counts each. CrownFall asks the group about 12 seconds after you log
  in and 3 seconds after you join a group, and gives everyone 20 seconds to answer.

Changed:

- **Need or Pass looks better.** It has a title bar like the mini panel's, the item with its kind under it, Need and
  Pass side by side across the window, and the time as a bar with the seconds under it. The seconds turn red for the
  last ten.
- **Need or Pass goes away** once you press Need or Pass.
- **Award Without Suicide asks what happened.** Passed or Sharded alone isn't enough: say a few words, like "Nobody
  needed it". The hint in the box changes with your pick, and Award Without Suicide waits until there are words.
- **The loot threshold warning** has an X that hides it until your next Raid.
- **The Log's search and Filter** stay at the top while the Log scrolls.
- **Copy for Discord, Shuffle and + New List** stay at the bottom of the Lists while they scroll.
- **Copy boxes** put the cursor in with the text already selected, so Ctrl+C copies straight away. Done is on the
  right.
- **Officers' copies** on Settings, Guild groups the officers by how their copy compares with yours. Behind yours,
  Different newest change and Has more than yours come first, one row each with when it was heard, and the group's
  note once. Same as yours is one line of names. A group of more than 12 shows 10 and "+N more".
- **Alts in Officers' copies.** An officer is one line under their main's name, however many of their characters said
  hello, and their newest hello decides how their copy compares. The alts that said hello open under the officer's
  row with "1 alt" or "2 alts". Same as yours has one of these for its alts.

Fixed:

- **A call closing as it opened.** When the Loot Master's own copy passed by itself before any other copy had
  answered, the call closed straight away, as with an item nobody in the group can use. A call now waits about 5
  seconds for the raid's copies before it can close early, and shows them under Waiting on until then. When nobody can
  use an item, everyone still passes by themselves, and the Loot Master decides what to do with it, such as Award
  Without Suicide.
- **The bid panel scrolls all the way down,** however tall it is. Before, you sometimes had to make the pop-out taller
  to reach the bottom.
- **Award Without Suicide fits** in the pop-out bid panel. When there isn't room beside the other buttons, it goes on
  its own line instead of running past the edge.
- **Item names with a suffix.** Need or Pass, the mini panel and their tooltips show the item's full name, like
  "of the Bear", not only the plain item.
- **The End Raid reminder** now comes when the Loot Master leaves the instance of a Raid they started inside it, took
  over inside it, or logged in inside it. Before, it came only after walking in from outside. A wipe's run back as a
  ghost doesn't count, and in a fight it waits until the fight ends.
- **Copy a backup** didn't put the cursor in the box, so there was nothing to copy from until you clicked in it.

## 0.3.2 (9 Dec 2026)

The Log points out anything that left the usual path, the footer keeps saying when your copy was last up to date, and
CrownFall checks your saved file for changes made outside the game.

New:

- **Worth a look.** The Log marks entries that left the usual path, like an Award that passed over a higher bidder, a
  Player moved up by hand or an Award taken back after the Raid ended. Hover the mark to see why. Filter, Worth a
  look, shows only those. A mark doesn't mean anything went wrong.
- **Your saved file is checked.** After you log in, CrownFall checks in the background that its saved entries are as
  they were made. One changed outside the game is set aside and fetched again from the other copies.

Changed:

- **Up to date as of** keeps its time after you log out, with the day once it isn't today. "No officer's copy heard
  from yet" is only for a copy that has never heard from one.
- **No officer's copy heard from yet** tells a raider theirs catches up once an officer with CrownFall is online.

## 0.3.1 (9 Dec 2026)

A call for bids is easier to follow in a raid of 40, and a Need you press for a raider without CrownFall looks like
what it is.

*Heads up:*

- *A raider without CrownFall now has a "+ Need" button in the call box. Once pressed it's a green Need with Take back
  beside it, which takes it back.*

New:

- **+N more.** In the call box, Waiting on, Passed, Passed automatically and Didn't answer show their first 10 names
  once they have more than 12, then how many more, like "+14 more". Press it to see them all, and Show fewer to go
  back. Need or Pass does the same with its Need and Passed lists.
- **The call box scrolls.** In a big raid, the raiders in the call box scroll by themselves. The time left stays at
  the top, and Close now, Show Need or Pass and Call again stay at the bottom. A raid of 10 or 20 fits without
  scrolling. The mouse wheel scrolls the raiders first, then the rest of the window.

Changed:

- **Need for a raider without CrownFall.** Under No CrownFall and Couldn't reach, it's a "+ Need" button until you
  press it. Then it's a green Need, so you can see at a glance it counts, with Take back beside it. Take back means
  they're not a bidder anymore. Before, the button read "Need (pressed)" and you pressed it again to take it back.
- **A line** sets the call's own buttons apart from the raiders above them.

## 0.3.0 (9 Dec 2026)

Copies share changes sooner, a call that combat pauses is fair to everyone in it, and CrownFall's words are shorter
and plainer.

*Heads up:*

- *When combat pauses a call, the countdown now waits until combat ends, and up to 30 seconds more for anyone asked
  who's still in combat. Then everyone gets at least 10 seconds to answer. The Loot Master needs 0.3.0 for this.
  Raiders on 0.2.0 still get the call, without the lines that say why it paused.*
- *Asking the other copies for what yours is missing works once every 30 seconds, from the round arrow at the bottom
  of the window, /cf sync or Check again on Settings' Guild tab. Your copy still asks by itself whenever it's
  behind.*
- *Many of CrownFall's words are new: shorter, and "combat" where they said "fight". What each button does is the
  same.*

New:

- **How your copy stands.** The footer, left of the version, says Up to date as of a time, Catching up with how many
  changes are left, Asking the other copies, Behind the officers' copies or No officer's copy heard from yet. Hover it
  for what it means. The round arrow beside it asks the other copies now, for raiders too.
- **Combat during a call.** If combat pauses a call with less than 10 seconds left, everyone gets 10 seconds once it
  ends. The Loot Master's CrownFall also pauses the countdown for anyone asked who's still in combat, up to 30
  seconds a call, and Need or Pass, Up for bids and the mini panel say who it's waiting for. The call still closes
  once everyone answers, and Close now still works. A callout under Loot and bids on Settings' Guild tab says so
  ahead of time.

Changed:

- **Sharing is faster.** A copy says hello as soon as the guild roster is read, and a fresh install asks for
  everything at once. A copy that's behind hears from an officer's copy within 2 seconds, down from 5 to 10, and asks
  for what it's missing within a second, down from 4. Anything that waited for combat goes out right after it ends.
  While its Raid runs, the Loot Master's copy leaves catch-ups to the other copies, so its calls never wait behind
  one.
- **One ask at a time.** Each copy answers one ask from each person every 25 seconds, so a copy that asks more often
  gets no more answers.
- **Guests** are explained where they show: pugs and anyone else from outside the guild.
- **Combat, not fight.** Every line you see says combat, the game's own word.
- **Plainer words.** 125 lines are shorter and plainer: Settings' help lines, raid night, the Lists and List Sets, the
  Log and its lines, chat lines, tooltips and the mini panel. An Award in the Log reads "Ada Brightwater won Cruel
  Barb from 3rd on the Weapon List." Plurals read right, like "1 more officer" and "1 second". The /cf help puts a
  colon after each command.
- **A newer version** reads "CrownFall 0.3.0 is out. You have 0.2.0."
- **Every copy box** says Cmd+C on a Mac too.
- **Mark as a guild member** is the new name of the Player menu's Joined the guild. The Log still says Joined the
  guild.

Fixed:

- /cf sync in combat said CrownFall would wait, though it did nothing. It now says "Not while in combat. Try again
  once combat ends."
- Officer Tasks' line for a List Set to delete for good read "Old Raids was archived Wed 9 Dec". It now says "was
  archived on Wed 9 Dec".
- The Export tab said the game checks were for this week, though they're never reset. It now says they're what the
  game let CrownFall do so far.
- The mini panel's Close tooltip was wrong. It now says "Closes the mini panel. Click the crown to open it again."

## 0.2.0 (9 Dec 2026)

CrownFall's first release: Suicide Kings Lists for your guild, calls for bids, Awards and one shared Log, gathered
from fourteen betas, with a New List Set that asks for the raid first.

*Heads up:*

- *Nothing works during a fight: CrownFall waits until it ends.*
- *What can't be undone takes the guild's sign-offs, the one who asks included: three to start, and the guild master
  can set 1 or 2. That's deleting a List Set for good, erasing all Lists and history, trimming the Log, importing a
  string, resetting the guild's settings and taking a Player off a List Set. A List Set made for testing takes one
  officer to delete.*
- *A first release, not yet through a whole raid night. Keep your old sheet going alongside it for the first few
  nights.*

Since 0.1.0-beta14:

- **New List Set** asks for the Raid first, then the List Set name, which fills in with the raid's name until you
  type your own. If that name is taken, it gets 2 after it, then 3. Hover the Raid button to see what it does. A line
  sets Start from apart.

New:

- **Lists.** List Sets for each raid, with Weapon, Armor and Tier Lists: Armor starts as Weapon reversed, and Tier is
  shuffled on its own. Make a List Set from pasted names, the guild's ranks or a copy; rename, archive and restore it
  on the List Sets page, or delete it for good. Move a Player up or down with a reason, roll in new members and Guests
  below the top 5, shuffle with a reason until the first Raid (Weapon and Armor as a pair), add a List for the kinds
  of items you pick, take someone off. Each List Set is for a raid, picked from Forever's raids even before the game
  lists them (or a dungeon, for testing), and starting a Raid there picks it. A new List Set is named after its raid
  until you type your own name. The Lists are a table with a coloured tag for each status (Present, Waitlist, Absent,
  Other group), Wins and Bid tags during a call, and your own row marked.
- **Raids.** Start a Raid and the group's Players are marked Present. Attendance shows who joined or left the group,
  anyone not on the Lists, and Add someone, with Present, Waitlist and Absent as one switch on each row. Two groups
  can raid on one List Set at the same time, and two List Sets can each run a Raid at once. Any officer in the group
  can Take over. A Raid ends itself 6 hours after its last entry, or at the weekly reset.
- **Groups of five.** A Raid can run in a dungeon with a party of five: calls for bids go over the party, and the
  winner line goes to party chat.
- **Loot and bidding.** Each boss's loot joins a queue in the order it dropped, one card per item, from the quality the
  guild picks (Rare to start); trash and chest loot too, under Trash. Officers can set an item to always be included
  or always skipped.
  Add an item by hand by dragging it or typing its ID. Call for bids: the call has its own box with who we're waiting
  on, who passed, and the bidders with what a win would replace, and the top Present bidder is highlighted. Anyone who
  can't use the item passes by themselves. Close now ends a call early, and the Loot Master presses Need for anyone
  without CrownFall. Award, Award Without Suicide (Passed, Sharded or Other, with a note), Reset bids, and Undo, which
  asks first.
- **Need or Pass.** Raiders with CrownFall answer in a small window with big Need and Pass buttons, the seconds left
  in gold and a bar that runs down. When it comes up for a call, the ready check sound plays and the game's icon on
  your taskbar flashes. Raiders outside the group are asked by whisper.
- **Where you stand.** A raider sees their Position on each List, and among those here tonight, with their missed
  weeks.
- **Latest winners.** A raider sees tonight's winners from both groups, newest first, with a link to the Log.
- **Winner line.** After an Award, CrownFall posts who won and who is next in group chat, or leaves the line to copy.
- **Log.** Every change, newest first, one night at a time or every night, 100 at a time, with Find, Filter (Just me,
  Only my groups, Every night, Hide undone entries, Kind of entry, List) and Copy for Discord.
- **Settings.** Guild (officers; the rules a Raid runs on stay fixed while any Raid runs), Loot (LC items, Loot
  exceptions and Kinds of items), Player, and Export on its own at the right. The Settings tab shows a count when
  another officer changed a guild setting or an item, and each line they changed says New. Changes on Guild wait for
  Save changes. Guild also shows each officer's CrownFall and whether it has the same Log as yours, with Check again.
- **Alts from guild notes.** When someone's guild note says "Alt of Thalos", "Thalos's alt" or "Main: Thalos
  Brightward", CrownFall suggests the link on Attendance and in a New List Set from the guild's ranks. Nothing is
  linked until an officer clicks.
- **Export.** Rows to paste into a spreadsheet (the Log, Positions or Attendance), by month and night, the CrownFall
  string for a backup or a new officer, and a readable copy CrownFall writes into its saved file at each logout or
  reload. Import shows what a string would add before officers sign off on it.
- **Sign-offs.** What can't be undone is asked by one officer and happens once the guild's sign-offs are in within 7
  days, each from the officer's own game: three to start, and the guild master picks 1, 2 or 3. In Reset and clean up,
  the guild master can ask to Erase all Lists and history, which clears CrownFall for the whole guild but keeps its
  settings, LC items and Loot exceptions, or to Trim the Log, which keeps the Lists and Players and makes the saved
  file smaller.
- **Officer Tasks.** A checklist in the title bar, with a small amber dot when something's in it, lists what waits for
  an officer: sign-offs, a reminder to save a backup string after each Raid, List Sets that look finished, updates
  from other officers and a newer CrownFall.
- **Sharing.** Officers' copies share every entry over the guild channel and catch up after a fight, a disconnect or a
  week away; raiders with CrownFall carry the Log and read everything. An entry another copy passes on joins once the
  officer who made it, or as many officers as Sign-offs needed, have it. A damaged entry in the saved data is set
  aside so the rest loads, and chat says so.
- **The crown.** A small crown button with a silver frame opens and closes the mini panel, the way you pick, and stays
  on your screen until you close the panel or hide it. Right-click it for a menu that opens the window, locks the
  crown in place or hides it. The minimap button and /cf always open the window.
- **The look.** A dark window with the crown and the guild's name in green in its title bar, tabs, a Raid bar with
  tonight's counts, and a footer that says whose view you're in. Flat buttons, rounded pills and tags, Marcellus for
  headings and Roboto Condensed for the rest. Help you only need once sits in an (i) you can hover. Where you pick
  one, the choices are round with a dot. The window and the crown each have a size, from 80% to 125%, under Settings,
  Player.
## 0.1.0-beta14 (9 Dec 2026)

Sizes for the window and the crown, a lock for the crown, a sound when a call asks you, and Attendance that reads
right with two Raids running at once.

*Heads up:*

- *When Need or Pass comes up for a call, the game's ready check sound plays and its icon on your taskbar flashes. To
  stop the sound, uncheck Play a sound when Need or Pass comes up under Settings, For you.*
- *New List Set starts from pasted names, the guild's ranks or a copy. Import a CrownFall string... is still on
  Settings, Export.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

New:

- **Size.** Settings, For you, Size has a row for Main window and one for Crown and mini panel, each from 80% to 125%.
  The main window's size goes for its pop-ups and the Need or Pass window too. Each stays where you put it, and a big
  window never runs off your screen. Reset my settings puts both back at 100%.
- **Lock the crown.** Right-click the crown and pick Lock the crown. Then neither the crown nor the mini panel's top
  bar drags it. A small lock shows in its corner while your mouse is over it. Unlock the crown is in the same menu.
- **A sound and a flash for a call.** When Need or Pass comes up by itself for a call, the ready check sound plays and
  the game's icon on your taskbar flashes, so you don't miss it in another window. Show Need or Pass doesn't play it.

Changed:

- **Attendance with two Raids.** An officer who isn't in a Raid's group sees it read-only, by the List Set they pick,
  with whose group it is and where. A Player in the other List Set's Raid says which group they're in tonight, with
  no buttons, so nobody is in two Raids at once. The Raid bar names each Raid running.
- **New List Set** has three ways to start: pasted names, the guild's ranks or a copy. A CrownFall string brings back
  the guild's whole Log, so Import stays on Settings, Export.
- **The Log's Filter** is a little taller, so it shows whole without a scroll bar.
- **Officer Tasks.** The checklist in the title bar says Officer Tasks for an officer.
- **The guild's name** beside CrownFall in the title bar is green.
- **Kinds of items** on Settings, Loot has soft lines between its columns.
- **The Crown's mini panel opens** is the new name of that section on Settings, For you.

## 0.1.0-beta13 (8 Dec 2026)

Clearer words for the armor setting and Sign-offs needed, a crown that stays on your screen, and round choices in
every menu where you pick one.

*Heads up:*

- *A click on the crown that closes the mini panel leaves the crown on your screen, so the next click opens the panel
  again. Close on the mini panel puts both away.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

Changed:

- **The armor setting** on Settings, Guild is now "Let raiders Need armor that isn't their type", with an example
  under it and what off and on do. The Log's Raid started line says the same: "raiders can Need other armor types."
  It works as before.
- **The crown** stays on your screen when a click on it closes the mini panel, through a reload too. Close on the mini
  panel, Hide the crown or a pick under Show the crown button puts it away. With Only in raids, it still goes after
  the raid. Its frame is silver now, to match the crown.
- **Round choices in menus.** Where you can pick only one, the choices are round with a dot on the one picked: the
  Raid menu in New List Set, Test in a dungeon, the List Set menu, and Export's month and night. Menus where several
  can be on keep square boxes.
- **Sign-offs needed** on Settings, Guild has 1, 2 and 3 beside its heading and plainer words. The six actions it
  covers sit three across, each with a small gold mark.

## 0.1.0-beta12 (8 Dec 2026)

The screens are tighter. Help you only need once sits in an (i), Attendance and the Log take less room, and a click
on the crown is the mini panel.

*Heads up:*

- *A click on the crown opens and closes the mini panel, and nothing else. To open the window, right-click the crown
  or use the mini panel's button.*
- *Settings, Loot has one box for an item now. Drag the item in or type its ID, then press Make it LC, Always include
  or Always skip.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

Changed:

- **Help in an (i).** Lines that say the same thing every night now sit in an (i) you can hover: beside the List
  names, on the Loot heading, beside the Log's Find box, at the top of Settings, Guild, and on LC items and Loot
  exceptions. A raider's Read-only line stays on the page.
- **Attendance, one line each.** A player's row is one line unless there's something to say. Someone Present outside
  the raid group, or Absent in it, says so in amber.
- **The Log.** Who recorded an entry is on its title line. An attendance entry names each status once: "Marked
  Present: Fenwick Hale, Varra Quillfeather." The Filter button looks like the one on the Lists.
- **Guild settings** say the lock once, at the top, and each locked group has a small lock on its heading.
- **Settings, Loot** has one box for an item, under Add an item, with Make it LC, Always include and Always skip.
- **Kinds of items** on Settings, Loot is three columns, each kind with its List in a small dropdown. A kind moved
  off its usual List shows the List in gold. Hover it to see who moved it.
- **New List.** How it starts is round choices, with Shuffled picked to begin with. The kinds are in three columns,
  and one line under them says what moves from where.
- **Round choices.** Every box where you pick one (Award Without Suicide, Add someone, a Player's characters) has
  round choices with a dot, side by side.
- **The crown.** Its tooltip is one line. A click opens and closes the mini panel and leaves the window as it is.
- **Where you stand** says "4th of 5", and says where you stand among those Present only when it's different.

## 0.1.0-beta11 (8 Dec 2026)

You can make a List Set for any of Forever's raids now, before the game lists them, and the amber dot is round.

*Heads up:*

- *Every officer should update, so every copy picks the same List Set when a Raid starts.*
- *New List Set no longer has Not listed: pick the raid it's for. A List Set made Not listed before still takes the
  raid of its first Raid.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

New:

- **Forever's raids, ready now.** New List Set's Raid menu lists Barrow Deeps, Hyjal Summit and Onyxia's Lair, even
  before the game's Group Finder does. Pick one, and starting a Raid in that raid picks the List Set, before or after
  the game lists it. The Log notes the first Raid there. Raids that open later come in an update.

Changed:

- **Plainer words.** For is now Raid. Its menu is one list of raids, then a line and Test in a dungeon...
- **Starting in another raid.** Starting a List Set in a raid other than the one it's for asks first. If it was picked
  before the game listed its raid, the question says it's for this raid from then on.
- **The amber dot** on the tasks icon, the bell and the Settings tab is round and lit from above. The dot in a round
  choice is round too.

## 0.1.0-beta10 (8 Dec 2026)

Guild settings wait for Save changes, the things that can't be undone have names that say what they do, and menus fit
their words.

*Heads up:*

- *Changes on Settings, Guild wait until you press Save changes. Until then nothing goes in the Log or to the other
  officers.*
- *Start over is now Erase all Lists and history, and a fresh start is Trim the Log. Both sit in Reset and clean up,
  at the bottom of Settings, Guild, with Reset the guild's settings.*
- *The tasks icon and the bell show a small amber dot in place of a number. Hover for how many.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

New:

- **Save changes.** On Settings, Guild, a change you make waits. A line under the sub tabs counts the changes not
  saved yet, beside Discard and Save changes, and the Settings tab gets an amber dot. Each changed setting says Not
  saved yet, with what's in force now. Putting one back takes it off the count. Save changes puts one Log entry for
  each setting that really changed, however many times you pressed + or -. The changes wait while you switch sub tabs
  or close the window, until a reload.

Changed:

- **Names that say what they do.** Erase all Lists and history and Trim the Log, everywhere they show: the buttons,
  the boxes, the sign-offs, the tasks list and the Log.
- **Reset and clean up.** Trim the Log, Reset the guild's settings and Erase all Lists and history each take one row,
  with the name and buttons on one line and what it does under it. The sign-offs they need are said once, above them.
  An ask that's waiting shows on its row, with who has signed off.
- **Sign-offs needed** says it in a short line, then lists the six things it covers by name. When it's 1, each box
  says exactly what happens as soon as you confirm.
- **Menus fit their words.** A menu widens for its longest choice, and a longer one wraps onto a second line. A menu
  opened near the right of your screen opens to the left.
- **The Log's Filter menu** starts with Show (Just me, Only my groups, Every night and Hide undone entries), then Kind
  of entry and List as round choices of one, then Clear filters once a filter is on. The Lists' Filter menu says why a
  choice can't apply in fewer words.
- **More room on Settings.** A setting nobody has changed no longer says so under itself. Check again sits beside
  Officers' copies. On Player, In combat and Show the crown button put their choices side by side, and the mini
  panel's four ways sit the way they do around the crown. A line marks where the sub tabs end and the page begins.
- **Words.** Boxes say check and uncheck. The tasks list leads with what you'd sign off on.

Fixed:

- Settings no longer shows Export on top of Guild, Loot and Player for a moment as it opens.
- A setting changed to the value it already has no longer goes in the Log.

## 0.1.0-beta9 (8 Dec 2026)

A List Set made for testing can go on one officer's word, and raiders no longer see an empty tasks icon.

*Heads up:*

- *Raiders no longer see the tasks icon in the title bar, since nothing in it was for them. It shows up when a newer
  CrownFall is out.*
- *Every officer should update, so a test List Set an officer deletes goes from their copy too.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

New:

- **Delete a test List Set.** A List Set made for a test dungeon reads, say, Deadmines (test) on the List Sets page,
  with Delete for good... on its row. One officer confirms and it's gone from every copy, whatever Sign-offs needed
  says. A List Set for a raid still takes the guild's sign-offs, and one that picked up a dungeon from its first Raid
  isn't a test one.

Changed:

- **The tasks icon** is for officers. A raider sees it only while a newer CrownFall is out.

## 0.1.0-beta8 (8 Dec 2026)

Your guild picks how many sign-offs it needs, each List Set knows which raid it's for, and old List Sets and a big Log
can be tidied away.

*Heads up:*

- *Sign-offs needed starts at 3. Testing alone, or with fewer than three officers? The guild master sets it to 1 or 2
  first, in Settings, Guild.*
- *An entry another officer's copy passes on now joins your Log once the officer who made it has been online, or once
  as many officers as Sign-offs needed have it. Until then it waits in Entries to check, as before.*
- *Every officer should update. From the first entry this version records, a Take off or a Reset of the guild's
  settings made without sign-offs on an older CrownFall is set aside, and the Log says Not applied.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

New:

- **Sign-offs needed.** In Settings, Guild, the guild master picks 1, 2 or 3 (3 to start). One number covers every
  sign-off. An ask already open keeps the number it was asked with, and at 1 it happens as soon as the officer
  confirms.
- **Which raid a List Set is for.** New List Set has For, a list of the game's Group Finder raids, so you can make a
  List Set anywhere. Standing in a raid, it starts on that one. Left Not listed, a List Set takes the instance of its
  first Raid, and the Log says so. Starting a Raid in one place on a List Set for another asks first.
- **Test in a dungeon.** Under For, Test in a dungeon... opens the dungeons, the one you're in first, so they don't
  crowd out the raids. A List Set for a dungeon shows as, say, Deadmines (test).
- **Tidy finished List Sets.** The tasks list offers to archive a List Set once the Log shows it's finished: another
  List Set for the same raid has raided in 3 raid weeks since, or a newer one has everyone on it and a Raid. Keep it
  stops the question. Once it's archived and you've copied a backup string since, the tasks list offers to delete it
  for good.
- **Fresh start.** In Settings, Guild, above Start over, the guild master can ask for a fresh start that makes the
  saved file smaller. Every List Set, List, Position, Player and alt stays, with the guild's settings, Loot lists and
  the last year's attendance; the Log before it goes from every copy. It takes the guild's sign-offs, and every
  officer needs this version. Once the Log passes 20,000 entries, the guild master's tasks list suggests one.

Changed:

- **Sharing is harder to fool.** One officer's copy can no longer vouch for another officer's entry. An entry counts
  on the word of the officer who made it, or of as many officers as Sign-offs needed.
- **Long menus** stop growing and scroll. A long list of raids or dungeons has a find box at its top.
- **The Log** says where each Raid started, or that it started outside any instance.

## 0.1.0-beta7 (8 Dec 2026)

Sign-offs for what can't be undone, a tasks list in the title bar, and Lists that start the way the sheet does.

*Heads up:*

- *Quit the game fully and start it again after you update. This build adds new icon files, and a reload doesn't
  read new files.*
- *A click on the crown now opens the mini panel. Shift-click it, or pick Open the window on its right-click menu,
  for the window. The minimap button and /cf still open the window.*
- *Settings' tabs are now Guild, Loot and Player, with Export on its own at the right. Always and Never are now
  Always include and Always skip, under Loot exceptions on the Loot tab.*
- *Delete on the List Sets page is now Archive. Deleting a List Set for good, importing a string, resetting the
  guild's settings and taking a Player off a List Set now take three officers' sign-offs, the one who asks included,
  so a guild with fewer than three officers can't do them. Every officer who asks or signs off needs this version.*
- *Shuffle asks for a reason, and works only until a List Set's first Raid.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

New:

- **Sign-offs.** Deleting an archived List Set for good, Start over, importing a string, resetting the guild's
  settings and taking a Player off a List Set are asked by one officer and happen once three officers, the one who
  asked included, have signed off within 7 days. A sign-off counts only when it comes from that officer's own game.
  The officer who asked can withdraw it. While it's open, a Player being taken off shows Taking off? on their row.
- **Start over.** In Settings, Guild, the guild master can ask to clear CrownFall for the whole guild: every List
  Set, Player, Raid and Log entry goes on every copy, while the guild's settings, LC items and Loot exceptions stay.
  Asking and signing off each take typing the guild's name, with Copy a backup beside it.
- **Import, read first.** Paste a CrownFall string and see what it would add (how many entries are new to your Log,
  the dates, who recorded them, any new List Sets) before you ask. Its entries join once three officers, each
  pasting the very same string, have signed off.
- **Tasks.** A checklist beside minimize, with a count, lists what waits for you: sign-offs to give, a reminder to
  save a backup string after a Raid ends (keep it somewhere safe, like your officers' Discord), Attendance updates,
  the other group's Awards, settings another officer changed and a newer CrownFall.
- **How Lists start.** A new List Set's Armor is its Weapon reversed, and its Tier is shuffled on its own. From
  pasted names Weapon keeps your order; with Shuffle them, or from the guild's ranks, Weapon is shuffled. The page
  says so before you create it, and again above its Lists.
- **Kinds of items per List.** A new List asks which kinds of items it's for (Rings, Trinkets, Cloaks and so on) and
  says where each goes now. Settings, Loot, Kinds of items shows each kind's List and who set it, with Change... to
  send it elsewhere.
- **Every night in the Log.** Filter, Every night shows what matches from every night, newest first, with a heading
  for each night.
- **Export by month.** The spreadsheet export picks a month, then a night, as far back as the Log goes. A very big
  export asks first.
- **Where the mini panel opens.** Settings, Player: down or up, to the right or the left of the crown.

Changed:

- **Archive.** An archived List Set leaves the list for everyone and keeps its Lists, Positions and Log, and an
  officer can restore it.
- **Shuffle** asks for a reason, which goes in the Log. Shuffling Weapon or Armor shuffles the one you pressed and
  makes the other its reverse; Tier and any other List shuffle alone. After a List Set's first Raid the button is
  greyed, with the reason.
- **The Log** shows 100 entries at a time, with Show 100 more, instead of stopping at 300.
- **The look.** The List Set's name in the title bar is gold. Filter's reasons sit small and grey under their
  choice, with a lock. Dates in the Log carry a short year, like Fri 5 Dec '26. Settings' tabs cast a soft shadow
  when the page scrolls under them. The mini panel's bell is a bell, and its title is smaller.
- **Faster with a big Log.** Logging out with years of entries takes seconds, not minutes, and the saved file is
  smaller.

Fixed:

- **Find and Just me** in the Log no longer stop with an error when the Log holds a roll-in.
- **Scroll bars** no longer linger beside a reused dialog, and dropdowns that fit show none.

## 0.1.0-beta6 (8 Dec 2026)

Officers choose which loot joins the loot queue, and loot from trash and chests can join too.

*Heads up:*

- *Loot now joins the loot queue from Rare up, whatever the group's loot threshold. Officers can change it in
  Settings, For the guild, under Loot and bids.*
- *Loot from trash and chests in a dungeon or raid now joins the loot queue too, under Trash, in the order it
  dropped.*
- *The LC items tab in Settings is now called Items.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

New:

- **Lowest quality for the loot queue.** Uncommon, Rare or Epic, in Settings, For the guild, under Loot and bids. It
  stays the same while a Raid runs. When the group's loot threshold is higher, the Loot panel says so: an item under
  the threshold that someone else loots never reaches the Loot Master's screen.
- **Always or Never.** In Settings, Items, officers can set an item to always join the loot queue, whatever its
  quality (a blue everyone wants), or never join (a crafting material nobody bids on). Drag the item in, or type its
  item ID or link. Each one shows who set it, and every change goes in the Log.
- **Trash and chests.** Loot from trash and chests joins by the same rules, in the order it dropped, under Trash. A
  chest a boss drops counts as that boss's loot.

Changed:

- **Item IDs are checked.** Mark LC, Always, Never and Add item tell you when a number isn't an item, instead of
  taking it.

## 0.1.0-beta5 (8 Dec 2026)

Headings in the font from the mockups.

*Heads up:*

- *Quit the game fully and start it again after you update. This build adds a new font file, and a reload doesn't
  read new files.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

Changed:

- **Headings** (the window's title, Loot, List Sets, an item's name in Need or Pass) use Marcellus, the font in the
  mockups, in place of the game's own.

## 0.1.0-beta4 (8 Dec 2026)

Everything our own check of the code turned up is fixed: officers' copies agree in more cases, catching up is
sturdier, and the window stays out of your way in a fight.

*Heads up:*

- *Still a beta for testing. Keep the old sheet going alongside it.*
- *CrownFall works your Lists out again from the Log when you log in. Where someone was rolled in and Players above
  them moved later, the newcomer now keeps the spot they rolled, so a Position or two can differ from beta3.*
- *An Undo that would wipe out another officer's later change to the same Players or item is set aside, and the Log
  says why. In a saved Log where that already happened, the later change comes back.*

Fixed:

- **Catching up.** A copy that was away a week gets everything, not just the last day: it asks for the entries it's
  missing by name, and one still behind an officer's copy asks for the whole Log (at most every ten minutes). Entries
  that arrive newest first no longer wait on each other forever. One copy answers a catch-up, officers' copies first,
  instead of everyone sending at once.
- **Messages the game won't send.** CrownFall notices when the game refuses a message and tries again, three tries in
  all. A call for bids that didn't go out shows Couldn't reach until it does.
- **Someone who isn't an officer any more.** An entry made by someone who has since left the guild or changed rank
  waits until an officer's copy vouches for it, instead of being turned away with everything after it. If the guild
  roster hasn't loaded yet, CrownFall looks again when it has.
- **Who counts as an officer.** Once it's picked, every copy takes a change to it only from the guild master.
- **Damaged saved data.** Every entry is checked before it joins the Log. A damaged one in your saved data is set
  aside and kept, the rest loads, and chat says so. A damaged entry in an import is skipped.
- **A Raid that ended too soon.** A Raid runs until the weekly reset by the clock, so a copy that works the reset
  out a little differently no longer ends it at once. If an older entry arrives after CrownFall ended a Raid or a
  waiting setting by the clock, that's taken back.
- **Undo and List Sets.** Copy List Set and New List Set keep what they copied, so undoing an older entry can't change
  another List Set. Where a List Set made before beta4 depends on it, Undo says so instead.
- **Small rules.** Guests to remove counts only the weeks after a Guest's reset. A bar typed in a List name becomes a
  slash. Reset settings puts back every setting except Who counts as an officer, and the Log names the ones that
  changed.
- **Group loot.** Each item is counted once, whether it showed in the loot window or as a roll. Two of the same item
  from one boss stay two, and trash loot after a kill isn't filed under the boss.
- **Guild members rolled in as Guests.** Someone on the guild roster counts as guild even when the game won't say.
  When CrownFall can't tell at all, they wait at the top of Attendance instead of becoming a Guest.
- **Realm names.** A name with your own realm on the end counts as the same Player.
- **Take over** keeps the Needs the Loot Master pressed for raiders without CrownFall and the answers whispered from
  outside the group.
- **Raiders outside the group** (asked by whisper) now hear when a call closes, how long is left, and when bids are
  reset.
- **Need or Pass** comes back after a fight only for someone who hasn't answered or closed it. Call again still asks.
- **Reset bids.** An item's LC can't be changed between Reset bids and its Award, and the button says why. A raider's
  Bids reset line goes once the item gets an Award or an Award Without Suicide.
- **In a fight.** Import, Copy, Merge and Create can't be used, nor Undo, Award, For you or Reset my settings, and
  the menu doesn't open. In Locked mode the mini panel's buttons lock too. In Fade mode the window comes back only
  once combat, the boss fight and the game's restriction are all over.
- **Typing boxes.** A typing box reused for something else lets go of what was typed in it, so the Log's Find text
  can't land in a Settings number. Locked number boxes in For the guild can't be typed in, and look dimmed.
- **The Loot Master asked in their own call** has Show Need or Pass on the call box and the mini panel.
- **A raider's mini panel** shows what Up for bids shows: the time left, "The call is closed." and the reset line.
- **Layout.** A long item name in Need or Pass no longer runs into the List line. A long name with two tags on Lists
  no longer runs under the Status pill. Latest winners' time fits a 12-hour clock.
- **Reset my settings** no longer stops the minimap button's hide and place from saving until a reload.

## 0.1.0-beta3 (8 Dec 2026)

Making a List Set works again, the crown stays where you put it, and officers can see each other's settings changes.

*Heads up:*

- *Still a beta for testing. Keep the old sheet going alongside it.*

Fixed:

- **Making a List Set.** Making a List Set, starting a Raid and everything else that writes to the Log stopped with
  an error ("attempt to call a nil value"). They work again.
- **The crown.** Minimize no longer loses the crown and its mini panel a moment later, and they come back after a
  reload until you close them. The mini panel has a Close button, and right-clicking the crown offers Show or Hide the
  mini panel and Hide the crown.
- **Button text** stays in the middle of the button after a click.
- **CrownFall's small box** (a confirm or a note) closes when a fight starts, so it never holds your keyboard in a
  fight. A note box no longer closes when another officer's change arrives.

New:

- **Settings changes between officers.** The Settings tab shows a count when another officer changed a guild setting
  or an LC item, and each line they changed says New. If two officers changed one setting at about the same time, the
  line says whose is in force. A change that waits for the Raid to end says so on its line and in the Log.
- **Officers' copies.** Settings, For the guild, shows each officer's CrownFall and whether it has the same Log as
  yours, with Check again.
- **Alts from guild notes.** When someone's guild note says "Alt of Thalos", "Thalos's alt" or "Main: Thalos
  Brightward", CrownFall suggests the link: Attendance offers Link to Thalos Brightward, Link as an alt fills the name
  in, and a New List Set from the guild's ranks starts that alt unticked. The officer note counts first, when you can
  see it. Nothing is linked until an officer clicks.

## 0.1.0-beta2 (8 Dec 2026)

The look we planned: the CrownFall window now looks like the mockups.

*Heads up:*

- *Quit the game fully and start it again after you update. This build adds new font and icon files, and a reload
  doesn't read new files.*
- *Still a beta for testing. Keep the old sheet going alongside it.*

New:

- **Where you stand.** A raider sees their Position on each List, and among those here tonight, with their missed
  weeks.
- **Latest winners.** A raider sees tonight's winners from both groups, newest first, with a link to the Log.

Changed:

- **A new look.** A dark window with the crown in its title bar, tabs, a Raid bar with tonight's counts, and a footer
  that says whose view you're in. Flat buttons, rounded pills and tags, new icons, and a new font (Roboto Condensed).
- **Lists.** A table with a header row, a coloured tag for each status (Present, Waitlist, Absent, Other group), Wins
  and Bid tags during a call, and your own row marked.
- **Loot and bidding.** Each item is a card with its type, the item up now is highlighted, and the call for bids has
  its own box: who we're waiting on, who passed, and the bidders with what a win would replace.
- **Need or Pass.** Bigger Need and Pass buttons, the seconds left in gold, and a bar that runs down.
- **Attendance.** Present, Waitlist and Absent as one switch on each row, and a callout when someone joins the group
  or isn't on the Lists yet.
- **Up for bids.** A raider's own answer shows as a coloured tag, with Show Need or Pass right under it.
- **Log, Settings and List Sets.** Night bands in the Log, settings in groups, and the List Sets in one card with
  Rename, Copy and Delete.
- **The mini panel and the small windows** have the same look.

## 0.1.0-beta1 (8 Dec 2026)

The first build for the game: everything planned so far, for a first test with two groups of five.

*Heads up:*

- *This is a beta for testing. Keep the old sheet going alongside it until the guild trusts it.*
- *Nothing works during a fight: CrownFall waits until it ends.*

New:

- **Lists.** List Sets for each raid, with Weapon, Armor and Tier Lists. Make a List Set from pasted names, the guild's
  ranks, a copy or an import; rename, delete and restore it on the List Sets page. Move a Player up or down with a
  reason, roll in new members and Guests below the top 5, shuffle, add a List, take someone off.
- **Raids.** Start a Raid and the group's Players are marked Present. Attendance shows who joined or left the group,
  anyone not on the Lists, and Add someone. Two groups can raid on one List Set at the same time. Any officer in the
  group can Take over. A Raid ends itself 6 hours after its last entry, or at the weekly reset.
- **Groups of five.** A Raid can run in a dungeon with a party of five: calls for bids go over the party, and the
  winner line goes to party chat.
- **Loot and bidding.** Each boss's loot joins a queue in the order it dropped; add an item by hand by dragging it or
  typing its ID. Call for bids: raiders with CrownFall answer Need or Pass in a small window, anyone who can't use the
  item passes by themselves, and the top Present bidder is highlighted. Close now ends a call early, and the Loot
  Master presses Need for anyone without CrownFall. Award, Award Without Suicide (Passed, Sharded or Other, with a
  note), Reset bids, and Undo, which asks first.
- **Winner line.** After an Award, CrownFall posts who won and who is next in group chat, or leaves the line to copy.
- **Log.** Every change, newest first, one night at a time, with Find, Filter (Just me, Only my groups, kind of entry,
  List, hide undone) and Copy for Discord.
- **Settings.** For the guild (officers; the rules a Raid runs on stay fixed while any Raid runs), LC items, For you,
  and Export.
- **Export.** Rows to paste into a spreadsheet (the Log, Positions or Attendance), the CrownFall string for a backup or
  a new officer, and a readable copy CrownFall writes into its saved file at each logout or reload.
- **Sharing.** Officers' copies share every entry over the guild channel and catch up after a fight or a disconnect;
  raiders with CrownFall carry the Log and read everything.
- **The crown.** A small crown button on your screen opens the window; right-click it for the mini panel. The minimap
  button and /cf always open the window.

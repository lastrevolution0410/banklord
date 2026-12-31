# What's new and planned

[← Overview](README.en.md) · [Deutsch](neuigkeiten.md) · **English**

What is done, what was just added and what is still planned. Updates arrive automatically: the website installs them itself, and the addon and Companion update on every PC. In game a `/reload` is usually enough afterwards.

**Guides:** [For members](mitglieder.en.md) · [For bank managers](bankverwalter.en.md) · [FAQ](faq.en.md)

---

## Planned

Ideas without a fixed date. Send wishes via **Help & feedback → Suggest an idea** on the website or `/bl help` in game.

| Idea | What it is about |
|---|---|
| Finish macOS and Linux | Setup, Companion and updater are still beta there; tests on real devices are missing |

---

## Done

### 1.17.5 – Bank scans are always applied automatically (31 Dec 2026)
- **No more approving:** open the guild bank, `/reload`, done. The stock on the website is up to date right away, in every guild.
- **The switch, password and extra code for it are gone.** Connected PCs simply keep working.
- **The safeguard stays:** if more than a third of the stock is suddenly missing or a scan conflicts with reservations, Banklord asks under **Inventory scan**.

### 1.17.4 – “Item unknown on the server” fixed (31 Dec 2026)
- **Orders arrive even if the bank scan has not been released yet.** Until now the website refused them. The stock itself still only changes once the scan is released.
- **Same item, different character:** WoW writes the character's level into every item link. Banklord now recognises the item anyway. This used to prevent orders and could block new scans.
- **No scan yet?** The order is no longer lost. It waits for up to three days and is sent again by itself after the next bank scan. Addon 0.21.4.

### 1.17.3 – Lighter “Items” window (31 Dec 2026)
- **No more constant rebuilding:** if WoW could not load an item, the list was rebuilt every half second. Now this happens at most once per item.
- **Check memory:** `/banklord debug` shows how much memory Banklord and all addons together use. Bug reports include the value too. Addon 0.21.3.

### 1.17.2 – Orders reach the bank character (31 Dec 2026)
- **Main orders, bank character ships:** the Companion now notices a new order within a few seconds instead of up to 15. If it is still on its way when you switch characters, “Orders” says so and Banklord offers to load it.
- **Several WoW accounts on one PC:** the Companion now uploads every account of the same WoW installation. Until now, orders from the second account were never sent. Old waiting orders may therefore still arrive. Please cancel them if you no longer need them.
- **Refused bank scan:** if the website does not accept a scan, the orders still get through.
- **Companion not running?** If nobody collects the order, Banklord now says so clearly. Addon 0.21.2, Companion 0.18.0.

### 1.17.1 – Orders no longer vanish silently (31 Dec 2026)
- **See what happened:** rejected, cancelled and delivered orders stay in the cart tab for three days. The result is also shown once in chat.
- **Not accepted?** The reason is now always shown. A single unreadable order no longer holds back the others.
- **More than six orders:** open ones come first, use the mouse wheel to see the rest.
- **For bank managers:** “Orders” shows how many accepted orders are still on their way to the website.
- Bug reports now include the way an order took, without names or items. Addon 0.21.1.

### 1.17 – Ordering without a website (30 Dec 2026)
- **Everything in game:** without the Companion your order goes by itself to the next bank manager who is online. They accept with one click and you see every step in the cart. This also works in guilds without any website. [More](bankverwalter.en.md#order-requests-in-game)
- **Choose the tabs:** when sharing the stock you decide which bank tabs the guild sees. The officer tab stays private if you untick it. [How it works](bankverwalter.en.md#sharing-the-stock-in-game)
- **Please choose once more:** if you already shared in 1.16, you are asked for the tabs after the next scan.
- **Own data addon:** the Companion now writes into “Banklord_Data”. Order status and connection stay, no matter which app updates the addon. Please keep both addons enabled.
- Only the guild leader, officers and bank managers are asked. Addon 0.21.0, Companion 0.17.0.

### 1.16 – Stock right in the game (30 Dec 2026)
- **Bank stock for everyone:** once a bank manager agrees, the whole guild sees the stock in game, even without website and Companion. [How it works](bankverwalter.en.md#sharing-the-stock-in-game)
- **More reliable messages:** when WoW throttles addon messages they are no longer lost. A reservation between bank managers only counts once the message has really left.
- **Ordering without the Companion:** Banklord looks for a bank manager who is online and hands the cart over.
- **Fixed:** scanning a single tab no longer replaces the whole stock. With several guilds you always see the right guild's stock. An interrupted cart hand-over no longer gets stuck. Orders no longer disappear when one of several guild websites does not answer for a moment.
- Quieter chat, entry in the addon menu at the minimap, preparation for CurseForge. Addon 0.20.0, Companion 0.16.1.

### 1.15 – Help on every page (30 Dec 2026)
- **Help button:** “❓ Help” at the top of every page explains in a few steps what you can do there and links to the right guide. In game, use the “?” in the Banklord window.
- **First steps:** new members, bank managers and admins see at a glance what is left to set up.
- **Orders** now tell you what happens next and whether you have to do anything.
- **Quick help:** answers to common problems and important terms under More → Help & Feedback.
- **Plainer language:** inventory scans and auto-approval explained without jargon.
- The [guides](README.en.md) have a new “I want to …” overview. Addon 0.19.0.

### 1.14 – Wanted board (30 Dec 2026)
- **Wanted board:** members add what they need and the guild bank does not have. Others take over an amount with “I'll farm this” and mark it as handed in. On the website, in game (new tab) and optionally in Discord (switch it on under Settings). [How it works](mitglieder.en.md#wanted-who-farms-what)
- **“Wanted” in tooltips:** while farming, the item itself tells you when someone needs it.
- **Tidy tab:** bank managers merge stacks and sort the open bank tab with one click.
- **Most used:** the cash book shows what the guild uses and how long the stock will last. Missing items become a request with one click under Restocking.
- The in-game catalog can also be sorted by quality and level. Addon 0.18.0, Companion 0.16.0.

### 1.13 – Safer in game (30 Dec 2026)
- 1.13.1: Banklord keeps working after a WoW patch: the update service adapts the addon to the new game version by itself. New help in the FAQ: “Banklord suddenly disappeared in game”. Addon 0.17.1.
- 1.13.0: Addon 0.17.0. Withdrawals only count what really arrives in the bags and report a used-up daily limit. Own Banklord dialogs instead of Blizzard’s popups (against “Banklord was blocked”, above all with a controller). “Transfer now” returns by itself after a fight. Blocked actions are attached to bug reports automatically. Fewer chat lines during the automatic scan. WoW Forever: first and last names also for mail, confirmation and coordination between bank managers.

### 1.12 – Managing accounts (19 Nov 2026)
- 1.12.20: Order mail subject: guild name and order number instead of “Banklord”. Addon 0.16.8.
- 1.12.19: WoW Forever: guild bank scan now works (there are no realms there). Addon 0.16.7.
- 1.12.18: Addon version raised to 0.16.6 so the changes from 1.12.16 and 1.12.17 reach the game automatically.
- 1.12.17: WoW Forever: characters with first and last name are fully recognised and shown; existing characters stored with the first name only are updated automatically.
- 1.12.16: The take-out window at the guild bank only opens when there are open orders. No more repeated “guild or realm unknown” message right after login.
- 1.12.15: Fixed the “missing rights” message after signing in (browser autofill triggered an operator search).
- 1.12.14: The website remembers the last selected guild (also after F5). Clear message instead of “FORBIDDEN”.
- 1.12.13: Guide “Appointing a new bank manager”: registration explained more clearly.
- 1.12.12: New guide **“Appointing a new bank manager”**: what the new manager does and what the admin does.
- 1.12.11: **The Companion lists every connected guild** by name, and each one can be removed on its own. If access is revoked or deleted on the website, the Companion notices and **stops sending anything there** (before, it retried every 15 seconds). **Simpler Companion:** only the connect code is shown at the top, with the right way to get it (Inventory scan → “Create connect code”). Once connected it says “✓ Connected”. Guild ID, key and file path are folded away under “For experts”.
- 1.12.9: **The Companion now starts quietly in the background** at login – no more browser window at every Windows start. Leftovers of the old “WoWGuildBank” version (its own window, a terminal, autostart) are removed automatically.
- 1.12.8: **All guides revised** with new pictures: invite code, forgot password, notifications, account & guilds, activity log, Discord settings, installation and the operator area (settings, e-mail, accounts). The FAQ has a complete table of contents, and the help page has a “For guild leaders” tile.
- 1.12.7: **New [guide for guild leaders](gildenleiter.en.md)** with pictures: register your guild for free, connect your PC, accept the first bank scan, bring in members. For a new guild the inventory scan page shows the “Create connect code” button right away, and checking a scan uses plain language. The sign-in page no longer flashes briefly when reloading.
- 1.12.6: this page is neatly sorted by version again.
- 1.12.5: No more cryptic “LOGIN_REQUIRED” message: when your sign-in has expired, the sign-in page simply appears again with a short note.
- 1.12.4: Tidier start page: sign in, “New here?” and “Register guild” are now tabs instead of one long list. Forgot password and invite code sit right below the sign-in form.
- 1.12.3: sending e-mail: accidental spaces before or after a pasted password are removed, and the form gives tips when signing in at the mail server fails.
- 1.12.2: if the test e-mail fails, the website now says exactly why (server unreachable, encryption, wrong user/password, sender rejected) – with the mail server's code.
- 1.12.1: **Operator → Accounts** now also finds accounts by character name and shows the characters; the browser no longer pre-fills the search box.
- 1.12.0: **Manage accounts:** under **Operator → Accounts** the operator locks and unlocks single accounts and resets passwords (link by e-mail or to pass on). Locked accounts are signed out at once, their Companion uploads nothing. The operator settings are laid out more clearly.

### 1.11 – Forgot password (19 Nov 2026)
- 1.11.0: **Forgot password?** The website can now send e-mails: the start page offers a reset link (valid for one hour, usable once). The operator enters a mailbox under **Operator → Settings → Sending e-mail**; the password is stored encrypted.

### 1.10 – Guild leaders sign up on their own (19 Nov 2026)
- 1.10.0: **Guild leaders sign up on their own:** if the operator switches it on, the start page offers “Sign up your own guild for free” – account and guild in one step, no invitation code. With a daily limit, a per-connection brake and the per-account limit. The operator can **lock** single guilds.

### 1.9 – WoW Forever (18 Nov 2026)
- **WoW Forever is supported:** its own game version on the website, the setup recognises the `_forever_` folder, addon, Companion and Wowhead links match. Forever has no realms; guilds are then recognised by name.
- Guide pages now show the Banklord icon in the browser tab too.
- 1.9.13: registering with an invitation now needs a password of at least 14 characters, like every other way (it said 12 before).
- 1.9.12: when setting up a **WoW Forever guild** the website no longer asks for a realm (Forever has none).
- 1.9.11: **Guild bank without a tab** (e.g. a new guild in Forever): no more five times “Number of bank tabs is invalid”; a manual scan explains it in one sentence. Gold still counts.
- 1.9.11: **Ordering more than there is:** game and website now say right away “Only X in the bank – the rest stays open until restocked”.
- 1.9.11: **Version hint:** if the addon sees a newer Banklord version in your guild, it tells you once (start the Companion, then `/reload`).
- 1.9.11: **Trial accounts:** WoW does not allow addon messages on trial accounts. Instead of waiting for the in-game confirmation forever, the addon points to a website invitation.
- 1.9.10: the decorative corner at the top left no longer covers the “Guild bank” button.
- 1.9.9: **Tidier stock count:** the top tells you at once whether a new scan is waiting for approval (“Check now”) or everything is up to date. Below are checking and automatic approval; connecting the Companion, uploading a scan by hand and drafts from the game are under **“Advanced”** (it opens by itself while no Companion is connected yet).
- 1.9.9: **Clearer guild bank:** “You can order: X pieces” instead of jargon, one big **“Add to cart”** button, wishlist buttons smaller below it, technical numbers under “Details”. Stock that is not approved yet is now called exactly that.
- 1.9.9: **Restock:** as long as no minimum stock is set, the form is at the top.
- 1.9.9: every page starts with a short **“What do I do here?”**.
- 1.9.8: **New navigation:** the three main ways **Guild bank · Cart · My orders** are big at the top. Wishlist, “Account & guilds” and Help & feedback are in the **“More”** menu. Management is a calm second row, and the active tab stands out clearly.
- 1.9.8: **“Account & guilds”:** your guilds with role and “Switch” on top; “Redeem invitation” and “Set up your own guild” only open when clicked.
- 1.9.8: the feedback inbox (reports of all guilds) now sits with the operator under **Operator → Feedback inbox**; Help & feedback only shows guides, reporting and your own reports.
- 1.9.7: **Clearer layout:** the former “System” tab is split. Guild admins find game version, Discord and the guild's PCs under **Settings**. The operator has a tab of their own, **Operator**, with three sections: **Guilds** (table with search, game version filter and pages), **Settings** (limit for new guilds, demo) and **Updates & releases**.
- 1.9.6: **Set up your own guild – for everyone:** guild leaders and bank managers set up their guild themselves under **Account → “Set up your own guild”** and then see the next steps. The operator decides how many guilds an account may set up.
- 1.9.6: **Operator area:** the website's operator sees all guilds in the guild picker and under **System**, can open any of them (written to the guild's activity log) and sets the limit. Feedback inbox, website updates, demo switch and release keys are now operator-only – guild admins manage only their own guild.
- 1.9.5: **One account for several guilds:** if you are already signed in, redeem another guild's invitation under **Account → “Join another guild”** – no second account needed. Registering with an e-mail that already has an account now tells you exactly that.
- 1.9.4: the guides now show real in-game pictures (cart, guild bank, mailbox, orders). Under “Orders” the page count fits on one line again (“1 order · page 1/1”).
- 1.9.3: **Order history and activity log in game** for bank managers and officers: Orders → **Activity log** (or `/bl verlauf`, `/bl protokoll`) lists the guild's latest orders – including finished, rejected and cancelled ones – and the same activity log as the website.
- 1.9.3: the website's activity log now also reads clearly for “mailed”, “expired”, “approved above the weekly limit”, in-game joins and changed order rules.
- 1.9.2: **Orders reliably reach the game:** WoW only reads the Companion's data while loading. After “Transfer now” Banklord therefore offers a second “Load now” after about 25 seconds – then the order is in game. The minimap number stays until then.
- 1.9.2: **“My orders” tidied up:** only open orders by default; ticking “Show finished” adds delivered, rejected and cancelled ones. The right-click hint no longer covers the urgent option.
- 1.9.2: an order you just sent shows “On its way to the website – status arrives with the next load”.
- 1.9.1: **New in-game cash book:** clear window with an overview per player, gold and items in columns, deposits green, withdrawals red, no longer editable (the shopping list can only be copied, not changed, too). **Gold like in the game** with coin icons and thousands separators (1,661 ● 57 ● 61 ●) – in game and on the website.
- 1.9.1: arrows that showed as empty boxes in game are replaced.
- 1.9.1: in game, **“My orders”** shows “Right-click an order: cancel” whenever something can be cancelled.

### 1.8 – As simple as it gets (18 Nov 2026)
- **No more typing `/reload`:** at the important moments Banklord shows a window in game with a **“Transfer now”** button – after you are confirmed as a new member, after an order, for managers after confirming a member and when closing the mailbox after sending. Never in combat.
- **Start page with “Ready in 3 steps”** and a big download button instead of a small link at the bottom.
- **Clear hints:** if the Companion is missing, the addon says exactly what to do. Waiting for the unlock shows “you do not need to do anything”.
- **Guides with pictures,** step by step, with a “Not working?” table. For bank managers: “Your routine in 3 steps”.
- Setup and Companion only explain the simple way (start WoW → “Connect”).
- 1.8.1: **Manager role per guild:** an alt in another guild where you are only a member no longer gets the manager tools there.

### 1.7 – Cash book and "Urgent" in game (18 Nov 2026)
- **Cash book in game:** the guild bank's gold and latest entries in the addon window (**Orders → Cash book** or `/bl kasse`).
- **"Urgent" in game:** tick the box in the cart or use `/bl order urgent`. Bank managers see urgent orders with a red **!** at the top.
- 1.7.1: **Guides and this page right on the website,** also without signing in (links on the sign-in page, under **Help & feedback** and in the footer). They come with every update and always match GitHub.

### 1.6 – Cash book, bank value and Discord (18 Nov 2026)
We first compared what other guild bank addons offer (e.g. Guild Bank Ledger, Guild Bank Manager, TOGBankClassic, GuildVault) and took the best of it:
- **Cash book:** gold and item log of the guild bank, kept permanently instead of only the last 25 entries. With filters, contributions per player and CSV download.
- **Gold and bank value:** gold in the guild bank and the estimated market value of all items (TSM or Auctionator), also per item.
- **Discord notifications:** new orders, approval needed, sent, below minimum stock.
- **Urgent orders:** can be marked "Urgent" on the website, visible under Orders and in Discord.
- **Create further guilds on the website,** e.g. for another game version.
- **Tooltips in every game version:** the values come straight from the game; since 1.5 this works for every game version.

### 1.5 – Game versions (18 Nov 2026)
- **One game version per guild:** Retail, MoP Classic, Classic Anniversary or Classic Era. One account can have guilds in several versions. Items and scans are never mixed.
- The game version is chosen during setup. Admins can change it under **System** while the guild has no stock yet.
- Wowhead links and icons match the guild's game version.
- Companion: every guild can use the Banklord.lua of its own WoW installation (e.g. `_retail_` and `_classic_`).
- 1.5.1: setting up new websites works again without a game version.
- 1.5.2: this "What's new and planned" page, linked under **Help & feedback** and in the footer.

### 1.4 – Order rules and partial deliveries (18 Nov 2026)
- **Weekly limit** per role. Above it an officer or admin approves ("approval needed").
- **Old orders** are cancelled automatically after a configurable number of days. Anything already sent stays booked.
- **View-only tabs:** items are visible but cannot be ordered.
- **Partial delivery:** bank managers can send part of an order, the rest stays open.
- **In-game notice** as soon as your order is on its way.
- **Cancel in game:** right-click your own order or `/bl cancel <no>`.
- **Tooltip:** shows "Guild bank: 20" on every item (can be turned off in the settings).
- **Shopping list** for bank managers, copyable for Auctionator and TSM (`/bl shopping`).
- 1.4.1: fixed partial deliveries and expired orders. Clearer website: order rules under **Orders**, account and system reorganised.

### 1.3 – Help and easier use (18 Nov 2026)
- **Help & feedback** in game and on the website: report bugs, suggest ideas, request a language.
- Bank managers can **reject** orders in game. Full bags stop withdrawing cleanly; next time only the rest is taken.
- Clearer in-game window: orders table with status and one action per order.
- Minimap button shows the number of open orders and blinks for new ones.
- Scans of all bank managers, officers and admins are accepted; automatic reconciliation for scans up to 12 hours.
- Companion and updater: one desktop icon, no flashing windows, saving no longer hangs.

### 1.2 – Joining in game (18 Nov 2026)
- **Unlock by confirming in game**, no codes to type.
- Bank managers never send an order twice.

### 1.1 – Bank managers in game (18 Nov 2026)
- **Bank manager tools in game:** withdraw, send, book automatically.
- A recipient character is required for website orders.
- Several guilds on one PC, times in local time.
- Setup with program icon and a hint about the Windows warning.

### 1.0 – First release (17 Nov 2026)
- **Catalogue** of the guild bank on the website, with search, categories and wish quantities.
- **Ordering** on the website and in game; review, approve and reject orders.
- **Stock scans** by the addon, reconciliation on the server, minimum stock and restocking.
- **One setup** for addon, Companion and automatic updates; signed updates.
- **Self-hosting** with a setup page; the website updates itself (with backup).
- Public **demo** with a sample guild, website in German and English.

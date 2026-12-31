# Frequently asked questions

[← Overview](README.en.md) · [Deutsch](faq.md) · **English**

**General**
- [How does my guild get Banklord?](#how-does-my-guild-get-banklord)
- [Does Banklord cost anything?](#does-banklord-cost-anything)
- [Is this allowed? Does it break Blizzard's rules?](#is-this-allowed)
- [Do I need the Companion?](#do-i-need-the-companion)
- [Do I have to update anything before playing?](#do-i-have-to-update-anything-before-playing)

**Usage**
- [My order is “waiting for the next bank scan” – what now?](#my-order-is-waiting-for-the-next-bank-scan--what-now)
- [Why do I have to `/reload` so often?](#why-do-i-have-to-reload-so-often)
- [Why is the stock not live?](#why-is-the-stock-not-live)
- [Does Banklord work with WoW Forever?](#does-banklord-work-with-wow-forever)
- [What happens if I order more than the bank holds?](#what-happens-if-i-order-more-than-the-bank-holds)
- [I have several characters and guilds – does that work?](#several-characters-and-guilds)

**Help**
- [I forgot my password](#i-forgot-my-password)
- [Banklord suddenly disappeared in game](#banklord-suddenly-disappeared-in-game)
- [How do I report a bug?](#how-do-i-report-a-bug)
- [I would like Banklord in my language](#i-would-like-banklord-in-my-language)

---

### How does my guild get Banklord?

Simply through our website, free and without your own server: [Guide for guild leaders](gildenleiter.en.md). If you prefer to run everything yourself: [Self-hosting](selbst-hosten.en.md).

### Does Banklord cost anything?

No. Banklord is a free fan project. Selling it or offering it as a paid service is not allowed under the [license](../LICENSE-ADDITIONAL-PERMISSIONS.md).

### Is this allowed?

Banklord is a normal addon and only uses the official addon interface. It does not automate gameplay: every click in the guild bank and every “Send” at the mailbox is done by the player. The Companion only reads the file WoW saves for addons; it does not interfere with the running game.

### Do I need the Companion?

For ordering in game with automatic transfer: yes. Without the Companion you can order on the website. Or simply order in game: Banklord brings the order to the next bank manager who is online by itself and shows its state in the cart. You also see the bank stock without the Companion if your guild [shares it in game](bankverwalter.en.md#sharing-the-stock-in-game). Bank managers need the Companion so that scans and deliveries reach the website.

### Do I have to update anything before playing?

No. The Updater keeps addon and Companion up to date automatically in the background – when Windows starts, continuously for new releases, and right after WoW closes. Just start WoW as usual through Battle.net.

### My order is “waiting for the next bank scan” – what now?

The website does not know the item yet because it has no matching bank scan. A bank manager opens the guild bank once, waits for the scan and types `/reload`. Your order is then sent again by itself the next time you load.

Tip for admins: under **Inventory → Auto-approval** the website takes over new scans by itself.

### Why do I have to `/reload` so often?

Addons are not allowed to access the internet in game. WoW only saves addon data on `/reload` or logout and only reads it while loading. `/reload` is the moment Banklord “talks” to the website. Since 1.8 you rarely have to type it: at the important moments a window with **“Transfer now”** appears.

### Why is the stock not live?

An addon can only read the guild bank's contents while someone has it open. The stock is therefore the state of the last scan; the website shows when that was.

### Does Banklord work with WoW Forever?

Yes, since 1.9. The setup finds the `_forever_` folder and installs the addon there too. On the website choose the game version **WoW Forever** when setting up the guild (or under **Settings**). Forever has no realms – that is no problem for Banklord, guilds are then recognised by name. Forever is still new: if you notice anything, please report it via **Help & feedback**.

A new guild often has **no bank tab** yet. Then there is nothing to count – gold deposits and withdrawals are still recorded in the ledger. As soon as you buy the first tab, the addon counts by itself the next time the guild bank is opened.

On a **trial account** WoW does not allow addon messages. Joining in game will not work then – ask your bank manager for an invitation to the website instead.

### What happens if I order more than the bank holds?

That is allowed. Banklord tells you how much is there right now. The bank manager first sends what the bank holds (“Take part”, “Send part”); the rest stays as an open order until restocked. You get a notice in game when a part is on its way. You can cancel the rest at any time, or the bank manager rejects it.

### Several characters and guilds

Yes. Every character is recognised on login and assigned to its guild. Each guild with its own Banklord website gets its own connection in the Companion.

Different game versions work with one account too, for example one guild in MoP Classic and one in Retail. Every guild has exactly one game version; items and scans are never mixed. When adding the guild in the Companion, choose the Banklord.lua of the matching WoW installation (`_retail_`, `_classic_`, `_anniversary_`, `_forever_`).

**One account for several guilds:** if you already have an account on the website and get an invitation from another guild, redeem it under **More → Account & guilds → “Redeem invitation”**. No second account needed; switch between your guilds at the top. Then create a connection code for the new guild under **Account** and paste it into the Companion under **“More guilds on this PC”**.

**Example MoP Classic, one realm:** characters A and B in the same guild, character C in another guild – that works. On every login Banklord notices which guild the character is in and only shows that guild's stock and orders. An in-game order always goes to the guild of the character you order with.

**Bank manager on one character, member on another?** The role belongs to your website account **per guild**, not to a single character:
- If you are bank manager in guild 1 and only a member in guild 2, your character in guild 1 has the manager tools and your character in guild 2 does not (since 1.8.1).
- Within **the same guild** all your characters have the same role – it is the same person. What a character may take from the guild bank is still decided by the guild rank in game.

### I forgot my password

On the start page, in the **“Sign in”** tab, click **“Forgot password?”** and enter your e-mail – you get a link that is valid for one hour. If the option is missing, the website has no e-mail set up; then the website's operator can help. Step by step with a picture: [Forgot your password?](mitglieder.en.md#forgot-your-password)

### Banklord suddenly disappeared in game

No minimap button, and `/banklord` does nothing? Usually the addon is only switched off:

1. In WoW go to the **character selection** and click **“AddOns”**.
2. Tick **Banklord**. If it says “out of date”, also tick **“Load out of date AddOns”** at the top.
3. Log in.

**Why does this happen?** If WoW says “Banklord has been blocked”, please choose **“Ignore”** (button **B** on a controller). **“Disable”** (button **A**) switches Banklord off completely. After a WoW patch Banklord adapts to the new game version by itself while the PC is running; restart WoW once afterwards.

### How do I report a bug?

- **In game:** `/banklord feedback` or the **Help & Feedback** tab in the Banklord window. The report is sent through the Companion with the next `/reload`.
- **On the website:** **More → Help & feedback**.
- **On GitHub:** [open an issue](https://github.com/lastrevolution0410/banklord/issues/new/choose).

There you choose **Report a bug**, **Suggest an idea** or **Request a language**. The report goes straight to the Banklord project; under **My reports** you see its status and the answer. Only what you enter and the version numbers are sent – no account or character data.

Please never include passwords, access keys or invitation codes.

### I would like Banklord in my language

Banklord is available in German and English. You can request more languages in game or on the website via **Help & Feedback → Request a language**, or on GitHub as a [language request](https://github.com/lastrevolution0410/banklord/issues/new/choose) – help with translating is very welcome.

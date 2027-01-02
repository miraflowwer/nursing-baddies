# Product


## Platform

ios

## Stack

Native macOS app in Swift and SwiftUI, Mac only, for macOS 26 and later. The platform value above is the closest available match for Apple-native design; Mac conventions (windows, menu bar, keyboard, pointer) take precedence over iPhone ones.

## Users

One person: a first-year BS Nursing student at FEU-NRMF. She tracks schoolwork by semester, with eight subjects in the current one, several of them split into lecture, lab or RLE. She knows about the app and will test early versions.

## Product Purpose

Nursing Baddies replaces her Google Sheets assignment tracker. It opens on her subjects with their totals, as the sheet did, and answers one question in a click: what should I work on today? It succeeds when she stops opening the sheet and no deadline surprises her.

## Positioning

The sheet records when things are due. The app works out when to start them, and can always say why an item is showing. On screen it calls itself "your planner"; "sheet" means her Google Sheet.

## Operating Context

- Her phone runs Android. Deadlines announced away from her Mac reach the app by pasting text.
- She adds items as teachers announce them, often with partial details ("possible jan '27", "surprise quiz before meeting").
- Deadlines cluster: six items fall on Monday, January 4, 2027.
- Work is handed in on paper, on Moodle or on Drive. Exams have a room and a time range.
- Notes hold what to bring, quiz coverage, rooms and remarks.

## Capabilities and Constraints

- Works offline, stores data on her Mac, has no account and uses no AI service. Speech is recognized by the Mac's own recognizer, on the Mac itself, in English, and the sound is not kept. If the Mac does not have its English speech files yet, it downloads them once, which needs the internet.
- She can add, change, move, delete and undo deadlines by speaking. Nothing she says changes her planner until she adds the list.
- It remembers up to 200 corrections of misheard words, in the same file as her work.
- The sheet is imported once. There is no sync with Google Sheets.
- Her vocabulary is kept in full:
  - Types: Project, Exam, Assignment, Test, Reporting, Activity, RDR, Retdem, Lab.
  - Statuses: Not Started, In Progress, On Hold, Passed, Reviewed, Finished.
  - Priorities: Very High, High, Medium, Low, Very Low.
- Ticking an item sets it to Passed, which in her sheet means handed in or done. Passed, Reviewed and Finished all count as complete.
- Notes stay plain notes. There are no separate prep lists.
- Dates may be exact, a month, or not set. Only exact dates get a countdown.
- One notification a day at most, at an hour she chooses from 6 AM to 10 PM. It is off until she chooses one, and a day with nothing due, late or to start gets none.
- A menu bar item gives access from any app. The app can start with her Mac, quietly in the menu bar, if she turns that on. Closing the window leaves it in the menu bar.
- She decides when to stop using the sheet. The app does not track changes made there after import.
- The app is not signed with a paid Apple certificate. She approves it once in System Settings, and possibly again after updates.

## Brand Commitments

- Name: Nursing Baddies, her own name for the tracker.
- Dieter Rams' ten principles are binding for every product and interface decision.
- An Apple interpretation of Rams: standard Mac controls, type, depth and motion, held to those principles. No imitation hardware.
- Distinctive, and practical first: one table with the columns of her sheet, in bands by subject or by day, one thing open at a time, nothing scattered. Priority and status keep the colors of her sheet, always behind the word.
- What is new lies in front on one sheet, totals stand above the table and filter it, and two real buttons stand where a decision is due.

## Evidence on Hand

- `reference/` (not committed): the sheet as XLSX, HTML and PDF. First semester has 30 completed items. Second semester has 14 open items under eight subject headings.
- First semester subjects, confirmed from her school portal.

## Product Principles

1. Say what to do now, and why.
2. Never show a number the app cannot justify. Unknown stays visibly unknown.
3. Easy to get used to beats complete. Recording something must take less effort than it did in the sheet.
4. Every addition has to earn its place; the default answer is no.
5. Her data is hers: readable, backed up and never trapped.
6. She decides. What was heard waits in front of her planner, in plain sight, until she adds it or throws it away.

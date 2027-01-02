---
name: Nursing Baddies
description: A native Mac deadline planner: one table in tinted bands, with its totals above it and one front sheet for what is new.
colors:
  page: "#FDFDFD"
  page-dark: "#19191B"
  back: "#F0F0F2"
  back-dark: "#101011"
  ink: "#19191B"
  ink-dark: "#F0F0F2"
  ink-strong: "#000000"
  ink-strong-dark: "#FFFFFF"
  soft: "#68686E"
  soft-dark: "#9D9DA4"
  soft-strong: "#3C3C41"
  soft-strong-dark: "#D2D2D8"
  hair: "#E4E4E9"
  hair-dark: "#303036"
  hair-strong: "#8E8E95"
  hair-strong-dark: "#77777F"
  line: "#B3B3BA"
  line-dark: "#4C4C53"
  line-strong: "#5A5A60"
  line-strong-dark: "#A8A8B0"
  bow-pink: "#D9468F"
  bow-pink-dark: "#FF8DC3"
  bow-pink-strong: "#B02A6E"
  bow-pink-strong-dark: "#FFA9D2"
  menu-bow: "#F0609F"
  band: "#FBE8F0"
  band-dark: "#38242E"
  band-soft: "#5B4A52"
  band-soft-dark: "#DBC1CC"
  band-line: "#F3D5E2"
  band-line-dark: "#4B303D"
  headings: "#FDF6F9"
  headings-dark: "#211C1F"
  pill-high: "#F9D3CF"
  pill-high-dark: "#5A2722"
  pill-high-text: "#8E241C"
  pill-high-text-dark: "#FFCAC4"
  pill-medium: "#FBE5A9"
  pill-medium-dark: "#51400F"
  pill-medium-text: "#634700"
  pill-medium-text-dark: "#FFE19A"
  pill-low: "#D7EBC6"
  pill-low-dark: "#29461F"
  pill-low-text: "#2B5A2A"
  pill-low-text-dark: "#C6E9B6"
  pill-calm: "#ECECEF"
  pill-calm-dark: "#2F2F35"
  pill-calm-text: "#3C3C41"
  pill-calm-text-dark: "#D2D2D8"
typography:
  writing:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "42px"
    fontWeight: 400
    lineHeight: 1.193
    letterSpacing: "-0.018em"
  number:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "32px"
    fontWeight: 400
    lineHeight: 1.193
    letterSpacing: "-0.018em"
  semester:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "20px"
    fontWeight: 400
    lineHeight: 1.193
    letterSpacing: "-0.009em"
  number-folded:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "19px"
    fontWeight: 400
    lineHeight: 1.193
    letterSpacing: "-0.007em"
  title:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "17px"
    fontWeight: 400
    lineHeight: "23px"
    letterSpacing: "-0.004em"
  title-folded:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "15px"
    fontWeight: 400
    lineHeight: 1.193
    letterSpacing: "0em"
  text:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: "20px"
    letterSpacing: "0em"
  small:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "13px"
    fontWeight: 400
    lineHeight: "18px"
    letterSpacing: "0em"
rounded:
  carried: "9px"
  day: "13px"
  circle: "50%"
spacing:
  margin: "40px"
  bar: "52px"
  header: "124px"
  fold: "46px"
  inset: "17px"
  after: "17px"
  hang: "28px"
  column-gap: "16px"
  commands: "18px"
  band: "30px"
  headings: "28px"
  totals-line: "30px"
  front-lip: "20px"
  front-behind: "28px"
components:
  header:
    backgroundColor: "{colors.page}"
    textColor: "{colors.soft}"
    typography: "{typography.writing}"
    height: "124px"
  microphone:
    textColor: "{colors.ink}"
    size: "44px"
  microphone-listening:
    textColor: "{colors.bow-pink}"
    size: "44px"
  page-name:
    textColor: "{colors.soft}"
    typography: "{typography.text}"
    padding: "6px"
  page-name-current:
    textColor: "{colors.ink}"
    typography: "{typography.text}"
    padding: "6px"
  folded-line:
    backgroundColor: "{colors.page}"
    textColor: "{colors.ink}"
    typography: "{typography.title-folded}"
    height: "46px"
  total:
    textColor: "{colors.ink}"
    typography: "{typography.number}"
  deadline-title:
    textColor: "{colors.ink}"
    typography: "{typography.title-folded}"
  fact:
    textColor: "{colors.soft}"
    typography: "{typography.text}"
  fact-open:
    textColor: "{colors.ink}"
    typography: "{typography.text}"
  circle:
    textColor: "{colors.soft}"
    rounded: "{rounded.circle}"
    size: "18px"
  circle-done:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.page}"
    rounded: "{rounded.circle}"
    size: "18px"
  command:
    textColor: "{colors.ink}"
    typography: "{typography.small}"
    padding: "6px"
  button-add:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.page}"
    typography: "{typography.small}"
    height: "28px"
  button-throw-away:
    textColor: "{colors.ink}"
    typography: "{typography.small}"
    height: "28px"
  planner-behind:
    backgroundColor: "{colors.back}"
    textColor: "{colors.ink}"
  band:
    backgroundColor: "{colors.band}"
    textColor: "{colors.ink}"
    typography: "{typography.title-folded}"
    height: "30px"
  pill:
    backgroundColor: "{colors.pill-calm}"
    textColor: "{colors.pill-calm-text}"
    typography: "{typography.small}"
    height: "21px"
  carried-title:
    backgroundColor: "{colors.page}"
    textColor: "{colors.ink}"
    rounded: "{rounded.carried}"
    padding: "0 12px"
  month-day-chosen:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.page}"
    rounded: "{rounded.day}"
    width: "30px"
    height: "26px"
  menu-bar-window:
    backgroundColor: "{colors.page}"
    textColor: "{colors.ink}"
    padding: "20px"
    width: "400px"
---

# Design System: Nursing Baddies

## Overview

**Creative North Star: "Her sheet, kept in order"**

On screen the app calls itself "your planner". It is one table with the columns she already knows from her Google Sheet: class, type, description, priority, status, date, time, days left and notes. A tinted band names a subject on Home and a day on Days, and its deadlines stand right under it. Above the table stand the totals, and each of them is a filter. The planner hangs from the line she writes on or speaks to, which is the largest thing in the window. Only what is new lies in front of it, on one front sheet, until she decides about it.

Dieter Rams supplies the order: nothing without a job, columns that do not move, a word with every color. The Mac supplies the material: San Francisco type, system menus and buttons, light and dark. Nothing imitates paper or a machine.

**Key Characteristics:**

- Four pages: Home, Days, Week and Month. Home comes first.
- The same table on Home and Days, in bands by subject or by day.
- Totals above the table: bars for types and priorities, a ring for the status. A click filters.
- Facts are changed where they stand: a pill opens its choices, a date opens the month.
- One front sheet for what is new, with a quiet planner behind it.
- One large line to write on or speak to, above everything else.
- System type in one weight, with few sizes.
- Gray neutrals, one pink that marks a place, and red, yellow and green that only ever stand behind a word.

## Colors

Near-neutral grays with a trace of blue, and the pink of the app's own bow. Each color has a light and a dark value. When Increase Contrast is on in System Settings, every color except the page and the one behind the front sheet changes to its `-strong` value, also while the app is open.

### Primary

- **Bow Pink** (`bow-pink`): the rule under the writing line, the caret, the microphone while it listens or is under the pointer, the underline of words the writing line has understood, the circle of a typed deadline that is about to be added, and the rule of a line, a band or a day that is about to take one. It reaches 3.95:1 on the light page and 8.23:1 on the dark one, which is enough for a rule or a caret and too little for text.

### Neutral

- **Page** (`page`): the window, the front sheet, the menu bar window, an open file's surroundings and the plate under a carried title.
- **Back** (`back`): the planner while the front sheet lies before it, a little darker than the page.
- **Ink** (`ink`): titles, notes, numbers, commands, the rule of an open line further down and under the shown year, and the button that adds. 17.3:1 in light, 15.4:1 in dark. Finished titles are ink at 62 percent.
- **Soft** (`soft`): names of columns, days left, hints and the reason a deadline is under Today or Start early. 5.4:1 in light, 6.5:1 in dark.
- **Hair** (`hair`): the rule between two lines.
- **Line** (`line`): the underline of words that can be changed, the rule of the line under the pointer or the caret, and the edge of the front sheet.

### Table

- **Band** (`band`): the line that names a subject or a day, a pale version of the bow. Words beside the name are `band-soft`, 7:1 or more, and a 1 point `band-line` closes it. **Headings** is the same tint at a third of its strength.
- **Pills** keep the colors of her sheet, calmer: red for Very High and High, yellow for Medium, green for Low, Very Low and In Progress, gray for everything else, including Not Started. The word on a pill reaches 4.5:1, and 7:1 with Increase Contrast. A check in `test/TableChecks.swift` holds that.
- **Bars and ring** use a stronger tone of the same colors. Types have no color of their own, so their bars are slate. So is On Hold in the ring.

**The Here Rule.** Pink says where something happens: the line she writes on, the caret, the open microphone, or the line that is about to take a deadline. On the front sheet the caret stands before the deadline her words are about, and nothing else there is pink. It never says what kind of work something is, how urgent it is or how far along.

**The Words Rule.** Status, priority and lateness are written out. A color may stand behind the word, never in its place, and no dot or symbol does. The only colors are those of her sheet, on pills and in the totals.

## Typography

**Font:** San Francisco, the system font, in its regular weight. The app asks the system for it by size. The font list in the tokens is for web documents.

| Size | Token | Used for |
|---|---|---|
| 42 | `writing` | the writing line, and her words while she speaks (30 in the smallest window, 22 in the menu bar window) |
| 32 | `number` | how much is to do, on top of the page |
| 20 | `semester` | the name of a semester, a year and a month, and what an unopened file says |
| 19 | `number-folded` | the number of a day in a week |
| 17 | `title` | the name of an open line, such as a new semester |
| 15 | `title-folded` | titles of deadlines, names on bands, titles in a day on Week, input fields |
| 14 | `text` | names, subjects, dates, the names of the pages, the numbers of a week that is only a line |
| 13 | `small` | notes, pills, names of columns, totals, commands, buttons, messages, titles in a day on Month |

Letter spacing is zero up to 15 and closes evenly to -0.018em at 25 and above. Day numbers use fixed-width digits.

**The One Weight Rule.** Size, gray and position carry the order. Bold appears once in the app: today's number in the small month that changes a date.

## Layout

The columns are decided by the width of the window and by nothing else, so a fact stands in the same place in every band of a page. From 1320 the planner stays 1240 wide and centered, while the tint of a band runs across the whole window. Its margins are 28 in the smallest window and 40 from 1200 on.

- **Before the description** stand the circle, the class (78 on Home, 190 on Days, where it says the subject too) and the type (108). **After it** stand priority (98), status (104), date (92), time (64), days left (70) and notes. Columns are 12 apart. What a band already says has no column: Days has no date and no days left.
- **The description** takes 62 percent of the room that is free, the notes the rest.
- **Below 1080** the time and the notes lose their columns and stand under the description, and the columns are 10 apart.
- **Bands** are 30 high, the headings of the columns 28. A row is as high as its words need: up to two rows of description (three below 1080) and three rows of notes. A hairline closes each row.
- **Totals** are as high as their longest list of bars, in rows of 18 with 14 above and below. Once the table is scrolled they become one line of 30, which stays under the header together with the headings. Week and Month have only that line.
- **Header:** 124 high (89 in the smallest window), solid, fixed. Its top row is 52 high and holds Home, Days, Week and Month. Under it the writing line starts at the number column, the microphone ends at the right margin, and the pink rule closes the header. A line that wraps pushes the planner down.
- **Front sheet:** its edge lies 20 below the last thing on it, and the page behind starts 28 below the edge.
- **Weeks:** seven equal columns between the margins, hairlines across only. On Month a week without work is 40 high, otherwise its titles stand 19 apart. On Week one week takes the height that is left, and the others are lines of 28.
- **Folded line:** 46 high (40 in the smallest window), one row of type. Other semesters, "Add a subject" and the work without a day on Week and Month are such lines.
- **Circles** hang 28 left of the class, at the left margin.
- **Window:** it opens at 1200 x 800 and is never smaller than 820 x 600.

**The Baseline Rule.** The first words of every column in a row stand on one baseline, and pills are centered on the capitals of that line.

**The One Open Row Rule.** At most one deadline is open. Opening the next closes the last.

**The One Table Rule.** Home and Days are the same table in another order. A new page never brings a third layout for a list of deadlines.

**The One Front Sheet Rule.** What is new and not added yet lies in front of the planner, on one sheet with its own edge. There is never a second one. Behind the edge the planner stays where it was, quiet, and comes back to full strength when she turns to it.

**The Two Buttons Rule.** Where a decision is due, and only there, stand two real buttons: what Return does, and the way out. Each says in words what it does and to how many deadlines. Everything else stays a word.

## Elevation & Depth

The planner is flat. Order comes from rules and distance. Two things cast a shadow, because they really are above it. A title while it is being carried: black at 20 percent, 12 blur radius, 4 down. The edge of the front sheet: black at 8 percent, 16 blur radius. Behind that edge the page is `back`, and everything on it is seen at 45 percent, or 73 percent with Increase Contrast. The month that changes a date and the menus are the system's own, with its material. An open file covers the planner with a solid page.

## Shapes

- **Rules:** straight, across the whole page. 1 point between lines and at the edge of the front sheet, 2 points under the writing line, on top of the open line and of a line about to take a deadline. The shown year has one as wide as its name, and the number of today or of a day about to take a deadline has one as wide as the number. The one under the writing line moves with her voice while the microphone is open, up to 8 points from its place.
- **Circle:** 18 across with a 1.3 line, empty or filled with a check. Nothing in between.
- **Capsule:** the pills, 21 high, and the chosen day in the small month that changes a date, 30 by 26.
- **Band:** a tint from edge to edge of the window, with square corners.
- **Plate:** only under a carried title, with corners of 9.
- **Button:** the system's own shape, only for the two on the front sheet.

No other fills, borders, boxes or rounded corners.

## Components

### Writing line

The first and largest thing in the window, with the caret in it whenever nothing else is being written. Empty, it says "Write or say what is due", or "Write or say what is missing" while a list waits. Words it understands get a pink underline as she types: a subject, a type, a date, a time, a priority. The new deadline appears on its line at once, and the right side of the header says what Return will do: "Return adds it to Tuesday, January 5". Words that match existing work list that work instead. One line can hold several deadlines, and pasted lines are a list to look over before Return adds them.

### Microphone

At the end of the writing line, drawn as large as its place allows, 27 high in a square of 44. It is an outline in ink, and filled and pink while it listens. A click or Command-L opens it, and a click, Return, "that's all" or "add them" closes it. So do 20 seconds without a word, 15 minutes in all, a closed window and a sleeping screen.

While it listens, her words run along the writing line and its rule moves with her voice, so she sees that she is heard. The Mac answers about once a second, so new words appear one after another over 0.4 seconds. With Reduce Motion the rule stays straight and the words appear at once. The first time, the header says "Getting English speech files, once: 40 percent", and "Getting ready to listen" until it hears.

### Front sheet

What she says or pastes lies in front of the planner, right under the writing line, on a sheet that ends with its own edge. It is named New, or Changes when nothing on it is new, and under the name stands "not in your planner yet". There is no number, because "4 New" looked like a date.

- **Its deadlines** stand in the same columns, without days left, each with its note under it. They have no circles, because a circle means done. "Remove" appears at the right end of the row under the pointer or the caret. Each one can be opened and corrected first.
- **Missing facts** are asked for where they belong: "Subject?" and "Day?", soft and underlined. A click offers the choices.
- **A change** to a deadline of the planner says what it was, such as "Was Jan 14". One that is to be deleted has its title struck through, "Will be deleted" under it, and "Keep it" in place of "Remove".
- **While she speaks** the caret stands before the deadline her words are about. Under the list stands a question, such as "Which quiz? The one on Monday or the one on Tuesday?", or else what was understood last, with an underlined Undo.
- **Under that,** small and soft, stand the deadlines that are "Already in your planner" and, once she has stopped, the sentences that were "Not used", so nothing she said disappears without a word.
- **When she has stopped,** two buttons follow: "Add all four to my planner", filled with ink, and "Throw all four away". One deadline is "it", two are "both". A mixed list says "Add three, change one, delete one" and "Throw the list away". Under them one soft sentence says where the new ones go, such as "Each one goes to its own day." Return adds the list, Shift-Command-Delete throws it away, and Undo brings it back.
- **The planner behind it** is quiet. The pointer over it, or opening something in it, brings it back to full strength.

### Home, Days, Week and Month

Four words at the top right. The current one is ink, the others soft. The same slot holds the promise while she types, speaks or carries, and the last change with an underlined Undo.

### Totals

- **On the left** how many are to do, in 32, and where they pile up: "Five are due Monday." On Home the name of the semester stands under it and opens a menu of all semesters.
- **Bars** for types and for priorities, with the number beside each bar, no axis. Types are in the order of their count, work without one last as "No type". Priorities go from Very High to Very Low.
- **Ring** for the status, with its words and numbers beside it. Each group adds up to the whole.
- **A click filters** the table, on every page. The others fade to 40 percent, and the left side says "Only high priority" with "Show all". A second click or Escape takes the filter off. Once nothing matches, the filter rests, so a page is never empty because of it.
- **When all is done** the totals are one sentence: "All 30 finished".

### Bands

- **A band** says its name, then in `band-soft` how many are to do, or which day it is: "January 4, in 4 days".
- **Finished work** is counted in its band as "4 finished". A click opens it under the rest, at 62 percent, and folds it again.
- **Add** at the right end opens one blank row in that band. What she writes there gets the subject or the day of the band. Return keeps it and leaves the row open for the next one, Escape closes it. There are no standing empty rows.
- **Rename** appears under the pointer, and Remove as long as nothing was ever written down for the subject.
- **About to take a deadline:** its rule turns pink.
- **Today** is always the first band of Days. When nothing is due it says so. Under that one sentence names what can be started early, soonest first: "Start early: Manual Interview Form, Quiz and two more". A name leads to its row.
- **No day yet** is the last band of work, with a rough date such as "Possible January" under the title. **Done today** comes after it.

### Folding lines

Other semesters, "Add a subject" and the next semester are lines that fold: name on the left, what they hold beside it. An open one has a 2 point ink rule, drawn from the left.

### Deadline

- **Listed:** one row of the table. The row under the pointer or the caret is a little darker, and only there the pills and facts can be clicked. An empty type shows nothing until then. One that was just added says "New" under its title until it is opened or the day ends.
- **Open, in place:** the title can be clicked and rewritten. Under it come the note, the files by name, one row of commands (Date and time, Not today or Work on it today, Add a file, Add a link, Delete) and one sentence that says why the deadline is under Today or Start early, or when it will be. The number of days in it can be changed. On the front sheet the command is Leave it out, or Keep it for one that is to be deleted.
- **Carried:** its title on a plate under the pointer, from any row or day. The band it would land on turns pink, and the header says what letting go does. At the edge of the window the page comes along.
- **Finished:** the circle fills, the check draws itself and the title goes to 62 percent. After a moment it travels to the finished work of its band on Home, and to Done today on Days until the day ends.

### Commands

Words, never buttons with a shape, except the two on the front sheet. Under a title they are ink; elsewhere they are soft, or `band-soft` on a band, and darken under the pointer. A command inside a sentence always has its underline. The area that takes the click is 6 larger on every side.

### Week and Month pages

The name of the month in 20, its neighbours as words on the right, then the names of the days. A month is a stack of weeks, each a ruled line with seven places. Weeks start on Sunday here, as in the small month that changes a date.

- **Month:** a day shows at most three titles, or two and "and four more". Days of other months are soft. A title such as "Quiz" gets its subject, and a late one ends with "late".
- **Week:** one week takes the height, with titles of up to three rows and the subject and time under them. The other weeks of the month are lines of numbers, underlined where a day has work. A click opens that week.
- **A day** opens under its week, as the same band and rows as on Days. Its titles stay in the week as soft words.
- **Today** has an ink rule under its number.
- **Without a day:** this work stands above the weeks on one folded line.
- **Totals** take one line under the header: "14 to do", then the counts of high priority and of work in progress, which filter too.

### Choosing a date

Opens at the date it changes. Six weeks, so its height never changes. Days with work are underlined, today is bold, the chosen day is an ink capsule. Under it: Today, Tomorrow, No date and a field for the time. Arrow keys and Return work.

### Files

Each file is its name, underlined. Remove appears on its row under the pointer. An open file covers the planner: its name on the left, Show in Finder, Open in and Back on the right, the pages below on the page color, and a workbook's sheets as a row of words under them.

### Home

The first page. The shown semester is the table: its totals, then a band for each subject in the order of her sheet, then "Add a subject". Under it stand the years and the other semesters, as the sheets of a workbook stand under its cells.

- **Years:** names in 20 beside each other, the shown one in ink over a 2 point rule, the others soft.
- **Semesters:** the other ones of the shown year, one line each: "All 30 finished". A click shows that one in place of the table. A line offers the next semester, as long as it belongs to the shown year. A year without anything says "Not started".
- **Subjects:** a band names what waits on the front sheet: "Reflection paper, not added yet".

### Menu bar icon

The app's bow, redrawn 21 by 16 with wider gaps around the knot, always in one pink (`menu-bow`) that reaches 3:1 on light and on dark wallpapers. Beside it stands the number of deadlines that are late or due today, in the menu bar's own text color, and nothing when there are none. While the app listens, a pink microphone takes its place. VoiceOver says "Nursing Baddies, three due".

### Menu bar window

A small planner, 400 wide, in this order:

- **Writing line** with its microphone and the pink rule. Under it stands what Return will add. The microphone opens the large window, because her words need the large line.
- **Late**, only when something is, each row with its date.
- **Today**, or one sentence: "Nothing is due today. Next is Monday, with four."
- **The next days**, one heading each, such as "Monday, January 4" with "in two days" at the right end, until about eight rows are filled. What does not fit is "and three more", which opens that day in the planner. "And one more" is never said, because the deadline itself takes the same row.
- **Also in progress**, up to three started deadlines that no heading above holds.
- **The bottom line**: "Open planner" and how many more there are. After a change it says what happened, such as "Quiz is done", with Undo. New deadlines that wait come first: "Look over the two new deadlines".

A row has its circle, its title, and in soft the subject in her short name and the time. Very High and High stand before them as the pill of the table. When all of it does not fit on one row, the pill and the soft words go under the title. The arrow keys go through the rows, Space finishes one, Return opens it in the planner, and a right click offers every change.

### App icon

A pink ribbon bow with two short tails, one flat shape on a transparent background. The accent is taken from it.

### Motion

Slow, steady and in response to her. Lines that fold and open take 0.62 seconds, a change within one deadline 0.48, a tick 0.34, a color under the pointer 0.24. What leaves is gone in 0.2 seconds, and what arrives starts 0.24 later, so two texts are never read through each other. Her words move along the writing line in 0.4. When the year changes, the lines slide sideways in its direction. With Reduce Motion everything changes in place.

## Do's and Don'ts

### Do:

- **Do** put every new kind of information in one of the columns before thinking of a new place.
- **Do** say what Return, or letting go, will do before it happens.
- **Do** place type by its baseline, with the measures in `Layout.swift`.
- **Do** write dates and counts the way she would say them: "Mon, Jan 4", "and four more".
- **Do** design the empty, late, very long and very full version of a line together with the normal one.
- **Do** show what was heard, and what was not used of it, before anything is added.
- **Do** let what is new lie in front until she adds it or throws it away.
- **Do** give a deadline one real place on every page. Its name anywhere else leads there.
- **Do** say "your planner" on screen. "Sheet" is only her Google Sheet.
- **Do** give everything the pointer can do a key and a VoiceOver action.

### Don't:

- **Don't** add a sidebar, cards, a detail window or a settings window.
- **Don't** add a second front sheet, or use a real button where no decision is due.
- **Don't** use the highlighter look: no color behind titles, no type sized by urgency, no work placed freely on the page.
- **Don't** add a color beyond those of the pills, give subjects or types one, or show a color without its word.
- **Don't** add a chart that cannot be clicked, or an axis.
- **Don't** half-fill a circle, or invent a sign that needs a legend.
- **Don't** imitate hardware or paper: no knobs, fake metal, torn edges or texture.
- **Don't** set text in pink.
- **Don't** show grades, percentages, streaks or praise.
- **Don't** repeat a fact the screen already shows.

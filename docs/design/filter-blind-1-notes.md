# Filter control: blind designer 1 notes

Designer kind: blind. Designer filter-blind-1. Mockup: `filter-blind-1.html` in this folder.

The page draws each concept at 375 px (phone, touch, 740 px tall) and 760 px (desktop or tablet,
pointer, 640 px tall), light theme only. The brief gives no height, so both heights are my choice.
Every frame is live, so a press really filters the sample list.

Deep links (append to the file URL): `#s=rest`, `#s=open`, `#s=pick`, `#s=active`, `#s=custom`,
`#s=empty`, `#s=cards`, `#s=nodata`. Add `&c=sheet`, `&c=sentence` or `&c=dial` to show one concept,
`&w=375` or `&w=760` for one width, `&l=0` to hide the Today and New marks, and
`&hide=sheet,dial` to cull concepts. Focus ids for the page: `filter-sheet`, `filter-sentence`,
`filter-dial`, each on the concept's 375 px frame.

Blind: I saw no current screen, so no choice cites the current app. The brief names only the
floating search field and the four-tab bar as existing, so those two get a "Today:" mark. Tabs 3
and 4 are placeholders, because the brief does not name them.

## Concepts

1. **Sheet.** The circle opens one sheet that holds all four groups. Each pick applies to the list
   behind it at once. The footer button shows the result count ("Show 141 packages") and closes
   the sheet. When a filter is on, the circle fills and shows a number badge.
   On 760 px the sheet becomes a 480 px popover above the bar.
   - Gain: you see every option in one place, and it is the pattern most people already know.
   - Loss: the sheet covers most of the list on a phone, so you see the live result mainly as the
     count. This is the least distinct of the three.
   - Pick: the safe choice if the owner wants the least to learn.
   - Owner grant: yes (adds a control and a sheet to the spec).
2. **Sentence.** The list header is a sentence that states what the list shows: "141 packages not
   here yet, newest first, ordered any time, handled or not." Changed words get a thick underline
   and shading. The circle moves the sentence down to the thumb, and pressing a word shows its
   choices under it.
   - Gain: the first screen always says what is filtered, in words, which covers "see at a glance
     that a filter is active." The editor is short, so most of the list stays in view.
   - Loss: it has two presses per change (word, then choice), and the header takes two lines of
     list space.
   - Pick: my pick. It answers the glance and "get back at once" needs best.
   - Owner grant: yes.
3. **Dial (bold).** The circle is a dial with one rim mark per group. A thick accent mark means
   that group is changed. Pressing it fans four round buttons out along the thumb's arc. Showing
   and Handled only flip with one press, and the label beside each button shows the new value
   right there. Sorted by and Orders from raise a ladder of full-label choices. Custom dates opens
   a small From and To card beside the ladder.
   - Gain: the two common toggles take one press each, and everything stays in thumb reach. The
     closed control shows which groups are on without words.
   - Loss: the rim marks have to be learned, and a stray press can flip a toggle. On 760 px with a
     pointer, the thumb-arc reason does not apply.
   - Pick: keep it as the bold option, and test it on a real phone before choosing it.
   - Owner grant: yes.

## Choices shared by all three

4. **Changes apply at once.** No separate Apply step. Gain: the list answers each press. Loss: a
   heavy filter on about 1,900 card lines runs on every press. Pick: apply at once.
5. **Default for Showing is "Not here yet".** This is my guess that the working view is what
   has not arrived. Gain: mail day opens on the open items. Loss: if the owner expects
   "Everything", the circle reads as changed when it is not. Pick: Not here yet.
   Owner grant: yes.
6. **Sort options.** The brief names newest, seller and amount outstanding. I added Oldest order,
   Most cards waiting and Largest order. On the card list, "Seller A to Z" becomes "Card name A to
   Z", because a pooled card line has no single seller. Gain: each one answers a mail-day question
   (what is late, who owes most). Loss: six choices make a bigger panel than three would. Pick:
   these six.
7. **Date presets.** All time, Last 7 days, Last 30 days, Last 90 days, This month, This year and
   Last year, plus Custom dates. The ranges count from today. Gain: the common windows take one
   press. Loss: "This month" and "Last 30 days" overlap. Pick: these seven.
8. **Each tab keeps its own filters.** Handled only is absent on the card list, and the badge,
   ring and sentence there never count it. Gain: switching tabs never changes a list you did not
   touch. Loss: two sets to remember. Pick: per tab. Owner grant: yes.
9. **The badge counts sort as a change.** The circle covers both narrowing and ordering, so a
   non-default sort counts as one. Gain: the circle shows any change from the default view.
   Loss: "1" can mean "sorted", not "filtered". Pick: count it.
10. **Filter emptied the list.** One sentence and one "Clear filters" button. The circle stays and
    still shows the active state (house rule ux-unknown-is-not-empty). "Clear filters" is the one
    name for this act in every concept. Gain: one press gets you out of the dead end. Loss: it
    clears every group, including the ones that did not empty the list. Pick: clear all.
11. **No data.** The circle is absent and the field stays. One sentence and one "Import orders"
    button. Gain: no filter control on a list that has nothing to filter. Loss: the button name
    is a guess, because the brief does not name the import act. Pick: hide the circle.
12. **Shape.** The circle and the field are a round pair. Cards, sheets and chips use the house
    8 px radius. Touch targets are 44 px or more. Colour is by role, with one teal accent. Every
    active cue also changes shape or adds a number, so it does not rely on colour alone. Gain: the
    pair reads as one bar. Loss: a pill field departs from the house 8 px radius. Pick: the round
    pair.
13. **Focus.** Opening moves focus to the current choice inside the panel, and Escape closes it
    and returns focus to the circle. Gain: a keyboard user lands on the choice. Loss: no focus
    trap is drawn, so Tab can leave the sheet. Pick: add a trap in the build.

## Critique (impeccable, single context: no agent tool here)

The detector found nothing. My own read found these, and I fixed them in the mockup:

- Chips, segments and date fields were 40 px tall. They are now 44 px.
- Sheet showed the count twice, in the header and in the field placeholder. The field now reads
  "Search".
- The Sentence header showed the sentence twice while the editor was open. The header now hides
  while the editor holds the sentence.
- Sentence date choices repeated "ordered" in every chip, which made the editor taller than the
  phone. "ordered" now stays in the sentence, and the chips read "in the last 30 days" and so on.
- The Dial ladder with custom dates ran off the top of the frame. The dates card now sits beside
  the ladder.
- The clear act had three names (Reset, Start over, Clear filters). It is now "Clear filters"
  everywhere.
- Opening did not move focus into the panel. It does now.

## Input needed

- Pick a concept, or cull with the Hide buttons.
- Should Showing default to "Not here yet" (item 5)?
- Should filters be per tab (item 8)?
- Critique questions: should a changed sort count toward "a filter is on"? Should the Dial's
  one-press toggles get an undo, or is the label at the press enough?

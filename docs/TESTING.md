# In-game checklist

## Alone, on a shaman

- [ ] No error at login. `/shammy check`: messages registered, and the number
      of totems known per element is right.
- [ ] In any group, even with players without the addon, `/shammy check` has no
      line about a message from someone not in the group.
- [ ] Right click on a bar button opens the assignments. The wheel over the bar
      moves the camera, and changes no totem.
- [ ] Left click casts the totem on the release, never on the press, with the
      game's "cast on key down" on and off. The border turns green, the time runs.
- [ ] Another totem of that element, from the spellbook: yellow, and the button
      shows that totem in grey, with the assigned one small in the corner. No
      totem: red, and grey with Nothing placed > "Icon in grey". The three settings of
      Look > By state > Another totem placed change it at once.
- [ ] The same in combat. No "action blocked" message.
- [ ] An assignment changed in combat shows in the button's left corner and
      applies after it.
- [ ] A key set on the Controls page casts (on the press if the game's option
      says so), and shows on the button.
- [ ] `/reload` keeps assignments and settings. Language switch works.

## Assignments window

- [ ] `/shammy`: the rows come in, each column in its element's color, every
      totem name fits. Drag it: `/reload` keeps the place.
- [ ] Changing a totem lights up the cell. The list shows icon and name.
- [ ] Settings > General > Assignments > Classic: the window changes at once.
      Icons, titles, buttons and the check fit; hovering lights a cell; the
      name's color says who you can assign. Back to Modern: as before.
- [ ] Clear asks for a second click and empties every cell.
- [ ] Minimap button: left click the assignments, right click the settings.
- [ ] Settings > General > Language changes this window too.

## Settings

- [ ] Elements: untick, drag to reorder. Vertical. Size, spacing, Reset.
- [ ] The assignments window has the same Unlock button, in both styles. With
      both windows open, a click on either changes the two, and so does
      `/shammy lock` or another profile.
- [ ] Moving: Unlock in the settings' title bar lights up and reads Lock. Drag
      the bar by a button; it follows the mouse, stays where it is let go (after
      `/reload` too), casts nothing, and the two place sliders follow. A plain click still casts. Locked it doesn't move.
- [ ] Moving in combat, unlocked: press a button, drag off it: a copy follows
      the mouse, and on release the bar is there, with no cast and no "action
      blocked". After combat and `/reload` it is still there.
- [ ] Entering combat in the middle of a drag gives no error.
- [ ] Notice > Style: five previews, readable and inside their tiles. A click
      on one changes the sample on the screen at once, with its icon and text
      size; Try it plays it. Each one also with a totem removed and with all.
- [ ] Notice: a sample shows while its page is open and goes when it closes.
      Every setting changes it at once; each position; dragging the sample; Try
      it plays it, with the sound, and the sample comes back.
- [ ] Visibility: each choice shows or hides the bar at once, on that page. On
      Layout, Look, Texts, Controls and Notice the bar always shows.
- [ ] Buttons with no totem assigned: unticked, they go at once.
- [ ] Corners cut the icon, the border and the sweep alike.
- [ ] The time left shows over the border, also with a thick border and a big
      text; the sweep never darkens the border, square or round.
- [ ] Texts: font, size, color, position, 4 m / 3:45.
- [ ] A new profile starts with the defaults; export and import.

## With another shaman with the addon

- [ ] A change by the leader lights up the cell on the other's window.
- [ ] Report writes a line per shaman in the group's chat, once.
- [ ] Clear by the leader empties the other's cells too. Without lead, Clear
      and Report are grey.
- [ ] The leader changes your totem: the notice says who and from which to
      which, and the button flashes. Several quick changes stay on one line.
      Clear says it in words. Your own changes give no notice.
- [ ] Each sees the other's row and totems within a few seconds.
- [ ] The leader picks a totem for the other: it changes on their bar.
- [ ] A totem the other shaman of the subgroup has is yellow in the list.
- [ ] Without lead you change your own row, and the leader sees it. The other
      rows are dim with a lock (Modern) or a red or green name (Classic), but
      for a shaman with "Anyone can assign my totems" on.
- [ ] A shaman without the addon shows as "no addon".
- [ ] A non-shaman leader can assign, and has no bar.
- [ ] Raid boss: the borders and times keep working.

# Design

- **[rules.md](rules.md)** is how the interface is drawn: colours, spacing, words,
  which component to use, and how to render a page without launching the app. Read
  it before changing anything a user sees.
- **[shots/](shots)** is what the app looks like now. The snapshot tests drew these
  from the real views, so they show neither glass nor the desktop behind the
  window. The commands are at the end of the rules.
- **[art/](art)** has the sources of the pictures in the README and on the site, one
  HTML file each. `hero.html#social` is the link card.

```sh
node docs/design/art/render.mjs            # all of them, with headless Chrome
node docs/design/art/render.mjs card-menu  # one of them
```

The pictures are drawings. When the app changes, check that they still show
something it does: the names, the port and the buttons in them are real ones.

The diagrams in `docs/*.svg` use the zone colours and a grey that reads on both a
light and a dark page.

## Influences

The redesign followed the *unslop* skill by Damir Sokolovsky: take the direction
from the product itself, then spacing, colour, icons, words, type and layout in
that order, and leave out the effects that make interfaces look alike. Here the
product is windows in numbered places, so numbered places are what has colour.

# Prime NOW — web (new version)

Mobile banking app frontend in plain HTML, CSS and JavaScript (ES modules, no build step).
On screens 600px and wider it is shown inside a phone frame.

## Screens
- `#/` **Dashboard**: top nav, accounts carousel, quick actions (with "More services"), leather card holder
- `#/cards`: all cards, one after another, with the total balance
- `#/cards/:id`: card details (balance, freeze, limits, info)

## Structure
```
index.html
css/  tokens.css      colours, type, radius, shadows, motion
      app.css         shell, phone frame, shared components (widget, sheet, toast, bars)
      dashboard.css   top nav, accounts, quick actions
      wallet.css      card face + leather card holder
      cards.css       card list + card details
js/   app.js          hash router + shared click handlers (data-back, data-soon)
      data.js         demo data (user, accounts, cards, services)
      state.js        in-memory UI state (balance visibility, card order, frozen cards)
      lib/            icons, formatting (৳ with lakh grouping), toast/sheet, leather SVG, nav
      components/     card face, sub-page bar
      sections/       dashboard sections
      screens/        one module per route
assets/images/        profile photo, logo
```

## Run
ES modules need a server (not `file://`):

```bash
python3 -m http.server 8081 --directory prime-now-web
```

# Prime NOW — web (3rd Version)

Dark-theme mobile banking app in plain HTML, CSS and JavaScript (ES modules, no build step).
On screens 600px and wider it is shown inside a 402 × 874 phone frame.

## Done so far
- **Background:** flat `#030303` with a blue glow at the top-left, matched to the reference screen.

Widgets and components come next, one section at a time.

## Structure
```
index.html
manifest.json        lets iOS open it full screen from the Home Screen
css/  reset.css
      tokens.css     colours, type, safe areas
      app.css        shell + desktop phone frame
      background.css app background (generated from a pixel fit of the reference; edit stops, not structure)
js/   app.js         entry point; sections mount into #app
```

## Run
ES modules need a server (not `file://`):

```bash
python3 -m http.server 8085 --directory prime-now-web-v3
```

On iPhone, add it to the Home Screen (Share → Add to Home Screen, "Open as Web App" on). It then
runs full screen, so the glow reaches behind the status bar as in the reference. In a Safari tab,
the page starts below Safari's own bar.

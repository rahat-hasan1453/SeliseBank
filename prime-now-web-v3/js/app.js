// Prime NOW, 3rd Version. Entry point.
// Only the background exists so far; widgets and components will mount into #app.

const app = document.getElementById('app');

// Sections are added here one at a time, in the order the user designs them.
const sections = [];

for (const render of sections) app.append(render());

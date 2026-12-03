// Tracks in-app history so Back returns to the previous screen,
// or to a parent screen when the page was opened directly.
const stack = [];

/** Records a visit. Returns true when it was a step back to the previous screen. */
export function track(path) {
  if (stack.length > 1 && stack[stack.length - 2] === path) {
    stack.pop();
    return true;
  }
  if (stack[stack.length - 1] !== path) stack.push(path);
  return false;
}

export function goBack(fallback = '/') {
  if (stack.length > 1) history.back();
  else location.hash = `#${fallback}`;
}

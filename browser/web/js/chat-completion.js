export function createChatCompletion(input, query) {
  let cycle = null;
  const reset = () => { cycle = null; };

  function handleTab(event) {
    const text = input.value;
    if (!query || event.defaultPrevented || event.target !== input ||
        input.disabled || input.readOnly || event.ctrlKey || event.altKey || event.metaKey ||
        input.selectionStart !== text.length || input.selectionEnd !== text.length ||
        !text.trimStart().startsWith("/")) {
      reset();
      return;
    }

    // Keep matching the original prefix, not the last candidate inserted by Tab.
    if (cycle && cycle.matches[cycle.index] === text) {
      const count = cycle.matches.length;
      cycle.index = (cycle.index + (event.shiftKey ? -1 : 1) + count) % count;
    } else {
      const matches = query(text);
      if (!matches.length) return reset();
      cycle = { matches, index: event.shiftKey ? matches.length - 1 : 0 };
    }
    const next = cycle.matches[cycle.index];
    if (next === text) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    input.value = next;
    input.setSelectionRange(next.length, next.length);
  }

  return { handleTab, reset };
}

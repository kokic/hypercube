export function downloadBlueprint(filename, blob) {
  const link = document.createElement("a");
  link.download = filename;
  const url = URL.createObjectURL(blob);
  try {
    link.href = url;
    link.click();
  } finally {
    // Browsers may resolve the URL after click() returns and expose no download completion event.
    setTimeout(() => URL.revokeObjectURL(url), 60_000);
  }
}

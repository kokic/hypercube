export async function pickBlueprintFile(accept) {
  const input = document.createElement("input");
  input.type = "file";
  input.accept = accept;
  try {
    return await new Promise((resolve) => {
      input.onchange = () => resolve(input.files[0] ?? null);
      input.oncancel = () => resolve(null);
      input.click();
    });
  } finally {
    input.onchange = null;
    input.oncancel = null;
  }
}

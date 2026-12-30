async function loadImage(url) {
  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`failed to load image: ${url}`);
  }
  const blob = await response.blob();
  const img = new Image();
  const src = URL.createObjectURL(blob);
  try {
    await new Promise((resolve, reject) => {
      img.onload = resolve;
      img.onerror = reject;
      img.src = src;
    });
    return img;
  } finally {
    URL.revokeObjectURL(src);
  }
}

export {
  loadImage,
};

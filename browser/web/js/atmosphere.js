function mixColor(a, b, amount) {
  return a.map((channel, i) => channel + (b[i] - channel) * amount);
}

export function sampleAtmosphere({ direction, daylight, intensity }, underwater, overcast) {
  const sun = underwater || overcast ? [0, 0, 0, intensity] : [...direction, intensity];
  if (underwater) {
    return {
      zenith: mixColor([0.005, 0.015, 0.05], [0.02, 0.05, 0.14], daylight),
      horizon: mixColor([0.025, 0.065, 0.14], [0.10, 0.25, 0.48], daylight),
      sun,
    };
  }
  if (overcast) {
    return {
      zenith: mixColor([0.025, 0.035, 0.06], [0.36, 0.42, 0.52], daylight),
      horizon: mixColor([0.06, 0.08, 0.13], [0.65, 0.71, 0.78], daylight),
      sun,
    };
  }
  const twilight = 4 * daylight * (1 - daylight);
  const horizon = mixColor([0.055, 0.085, 0.16], [0.6, 0.8, 1], daylight);
  return {
    zenith: mixColor([0.012, 0.022, 0.065], [0.30, 0.52, 0.92], daylight),
    horizon: mixColor(horizon, [0.96, 0.53, 0.35], twilight),
    sun,
  };
}

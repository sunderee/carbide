// Capture provenance is validated before repository images are replaced.
export function versionFromWelcome(text) {
  const match = /^v?(\d+\.\d+\.\d+)$/.exec(text.trim());
  if (!match) throw new Error(`Unrecognized deployed Carbon version: ${text}`);
  return match[1];
}

export function validateCapture(pin, version, stories, themes, results) {
  if (version !== pin.carbonReactVersion) {
    throw new Error(`Deployed Carbon ${version} differs from pinned ${pin.carbonReactVersion}`);
  }
  const expected = new Set(stories.flatMap(s => themes.map(t => `${s.component}/${t}`)));
  const actual = new Set();
  for (const result of results) {
    const key = `${result.component}/${result.theme}`;
    if (!result.ok || !expected.has(key) || actual.has(key)) {
      throw new Error(`Incomplete, unknown or duplicate capture: ${key}`);
    }
    actual.add(key);
  }
  if (actual.size !== expected.size) throw new Error('Capture batch is incomplete');
}

// Selects the comma-separated component slugs in `only`, or every story.
export function selectStories(stories, only) {
  if (!only) return stories;
  const slugs = new Set(only.split(',').map(slug => slug.trim()).filter(Boolean));
  const selected = stories.filter(story => slugs.has(story.component));
  if (selected.length === 0 || selected.length !== slugs.size) {
    throw new Error(`Unknown component in capture selection: ${only}`);
  }
  return selected;
}

// Adds a partial batch to the committed manifest. Components outside the batch
// keep their images, hashes and capture record; recaptured ones move to it.
export function mergeManifest(previous, batch) {
  if (
    previous.source !== batch.source ||
    JSON.stringify(previous.themes) !== JSON.stringify(batch.themes) ||
    previous.referenceReview.carbonCommit !== batch.referenceReview.carbonCommit
  ) {
    throw new Error('A partial capture must share the source, themes and pin of the manifest');
  }
  const captured = new Set(batch.stories.map(story => story.component));
  const kept = items => items.filter(item => !captured.has(item.component));
  return {
    ...batch,
    stories: [...kept(previous.stories), ...batch.stories],
    results: [...kept(previous.results), ...batch.results],
    captures: [
      ...previous.captures
        .map(capture => ({...capture, components: capture.components.filter(c => !captured.has(c))}))
        .filter(capture => capture.components.length > 0),
      ...batch.captures,
    ],
    imageSha256: {...previous.imageSha256, ...batch.imageSha256},
  };
}

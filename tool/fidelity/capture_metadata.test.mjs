import test from 'node:test';
import assert from 'node:assert/strict';
import {versionFromWelcome, validateCapture, selectStories, mergeManifest} from './capture_metadata.mjs';

const pin = {carbonReactVersion: '1.123.0'};
const stories = [{component: 'button'}], themes = ['white', 'g100'];
const results = themes.map(theme => ({component: 'button', theme, ok: true}));

test('version is observed from the deployed Welcome caption', () => {
  assert.equal(versionFromWelcome(' v1.123.0 '), '1.123.0');
  assert.throws(() => versionFromWelcome('unknown'), /Unrecognized/);
});
test('wrong deployment, missing, failed and duplicate frames cannot be stamped', () => {
  validateCapture(pin, '1.123.0', stories, themes, results);
  assert.throws(() => validateCapture(pin, '1.119.0', stories, themes, results), /differs/);
  assert.throws(() => validateCapture(pin, '1.123.0', stories, themes, results.slice(0, 1)), /incomplete/);
  assert.throws(() => validateCapture(pin, '1.123.0', stories, themes, [{...results[0], ok: false}, results[1]]), /Incomplete/);
  assert.throws(() => validateCapture(pin, '1.123.0', stories, themes, [...results, results[0]]), /duplicate/);
});
test('a capture selection rejects unknown slugs and defaults to every story', () => {
  const all = [{component: 'button'}, {component: 'menu'}];
  assert.deepEqual(selectStories(all, undefined), all);
  assert.deepEqual(selectStories(all, 'menu'), [{component: 'menu'}]);
  assert.throws(() => selectStories(all, 'menu,typo'), /Unknown/);
  assert.throws(() => selectStories(all, ','), /Unknown/);
});
test('a partial batch keeps other references and moves recaptured provenance', () => {
  const manifest = (components, stamp) => ({
    source: 'https://example.test',
    capturedAt: stamp,
    themes,
    stories: components.map(component => ({component, stamp})),
    results: components.map(component => ({component, stamp})),
    captures: [{capturedAt: stamp, components}],
    referenceReview: {carbonCommit: 'a'},
    imageSha256: Object.fromEntries(components.map(c => [`${c}/white.png`, stamp])),
  });
  const merged = mergeManifest(manifest(['button', 'tag'], 'old'), manifest(['tag', 'menu'], 'new'));
  assert.deepEqual(merged.captures, [
    {capturedAt: 'old', components: ['button']},
    {capturedAt: 'new', components: ['tag', 'menu']},
  ]);
  assert.deepEqual(merged.stories.map(s => `${s.component}:${s.stamp}`), ['button:old', 'tag:new', 'menu:new']);
  assert.deepEqual(merged.results.map(s => `${s.component}:${s.stamp}`), ['button:old', 'tag:new', 'menu:new']);
  assert.deepEqual(merged.imageSha256, {'button/white.png': 'old', 'tag/white.png': 'new', 'menu/white.png': 'new'});
  assert.throws(
    () => mergeManifest({...manifest(['button'], 'old'), referenceReview: {carbonCommit: 'b'}}, manifest(['tag'], 'new')),
    /must share/,
  );
});

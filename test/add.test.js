const test = require('node:test');
const assert = require('node:assert');
const { add } = require('../src.js');

test('add() adds two numbers', () => {
  assert.strictEqual(add(2, 3), 5);
});

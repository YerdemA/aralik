import assert from 'node:assert/strict';
import test from 'node:test';

import { cleanLook, lookFields, looksOf } from '../src/look.js';

test('accepts only valid mascot codes', () => {
  assert.equal(cleanLook('011100000'), '011100000'); // the philosopher
  assert.equal(cleanLook('124433354'), '124433354'); // every last option
  assert.equal(cleanLook('200000000'), null); // no third gender
  assert.equal(cleanLook('000000060'), null); // six glasses: 0…5
  assert.equal(cleanLook('000000005'), null); // five hair colours: 0…4
  assert.equal(cleanLook('01110000'), null); // eight digits: too short
  assert.equal(cleanLook('0111000000'), null);
  assert.equal(cleanLook('01110000a'), null);
  assert.equal(cleanLook(null), null);
  assert.equal(cleanLook(undefined), null);
});

test('a look with newer parts carries the nearest 1.2.0 look first', () => {
  const code = '01111004401117d0b6b8'; // as in mascot_look_test.dart
  assert.equal(cleanLook(code), code);
  assert.equal(cleanLook('01111004401117d0b6b'), null); // too short
  assert.equal(cleanLook('011110044' + '01117g0b6b8'), null); // no such hat
  // Every last option: Ramazan's and bayram's parts are at the ends.
  assert.equal(cleanLook('124433354' + '12667f5e8dc'), '124433354' + '12667f5e8dc');
  assert.equal(cleanLook('124433354' + '12667f5e8dd'), null);
  assert.equal(cleanLook('01111004401117D0B6B8'), null);
  assert.deepEqual(lookFields(code), { look: '011110044', look2: code });
  assert.deepEqual(lookFields('011110044'), { look: '011110044' });
  assert.deepEqual(lookFields(null), { look: null });
  assert.deepEqual(looksOf([code, '011100000']), {
    looks: ['011110044', '011100000'],
    looks2: [code, '011100000'],
  });
  assert.deepEqual(looksOf([null, '011100000']), { looks: [null, '011100000'] });
});

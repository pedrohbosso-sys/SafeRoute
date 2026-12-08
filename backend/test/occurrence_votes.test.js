const test = require('node:test');
const assert = require('node:assert/strict');

const { registerCommunityVote } = require('../occurrence_votes');

function activeOccurrence(overrides = {}) {
  return {
    usuarioId: 1,
    status: 'ativo',
    votos: {},
    validacoes: [],
    ...overrides
  };
}

test('allows one evaluation and rejects a repeat vote', () => {
  const occurrence = activeOccurrence();

  assert.equal(registerCommunityVote(occurrence, 2, 'confirmar'), null);
  assert.deepEqual(occurrence.votos, { 2: 'confirmar' });

  const error = registerCommunityVote(occurrence, 2, 'confirmar');
  assert.equal(error.status, 409);
  assert.match(error.message, /já avaliou/);
});

test('does not allow changing the evaluation to the opposite choice', () => {
  const occurrence = activeOccurrence({ votos: { 2: 'confirmar' } });

  const error = registerCommunityVote(occurrence, 2, 'liberar');
  assert.equal(error.status, 409);
  assert.deepEqual(occurrence.votos, { 2: 'confirmar' });
});

test('allows different users to evaluate the same occurrence', () => {
  const occurrence = activeOccurrence();

  assert.equal(registerCommunityVote(occurrence, 2, 'confirmar'), null);
  assert.equal(registerCommunityVote(occurrence, 3, 'liberar'), null);
  assert.deepEqual(occurrence.votos, { 2: 'confirmar', 3: 'liberar' });
});

test('rejects votes on own or inactive occurrences', () => {
  const ownError = registerCommunityVote(activeOccurrence(), 1, 'confirmar');
  const inactiveError = registerCommunityVote(
    activeOccurrence({ status: 'liberado' }),
    2,
    'liberar'
  );

  assert.equal(ownError.status, 403);
  assert.equal(inactiveError.status, 409);
});

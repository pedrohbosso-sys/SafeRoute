function registerCommunityVote(occurrence, userId, action) {
  if (action !== 'confirmar' && action !== 'liberar') return null;
  if (occurrence.status !== 'ativo' && occurrence.status !== 'confirmado') {
    return {
      status: 409,
      message: 'Esta ocorrência não está mais ativa para avaliação.'
    };
  }
  if (String(occurrence.usuarioId) === String(userId)) {
    return {
      status: 403,
      message: 'Você não pode avaliar sua própria ocorrência.'
    };
  }

  const voterId = String(userId);
  const votes = occurrence.votos && typeof occurrence.votos === 'object' && !Array.isArray(occurrence.votos)
    ? occurrence.votos
    : {};
  const alreadyVoted = Object.prototype.hasOwnProperty.call(votes, voterId);
  if (alreadyVoted) {
    return {
      status: 409,
      message: 'Você já avaliou esta ocorrência. Só é permitido um voto por pessoa.'
    };
  }

  occurrence.votos = { ...votes, [voterId]: action };
  return null;
}

module.exports = { registerCommunityVote };

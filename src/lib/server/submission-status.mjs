const fallbackReason = "Submission did not meet review requirements.";

export function readPublicSubmissionState(status) {
  return status === "pending" || status === "approved" ? status : null;
}

export function publicRankReadiness(status, score) {
  return status === "approved" && score !== null && score !== undefined;
}

export function readRejectionReason(note) {
  const value = typeof note === "string" ? note.trim() : "";
  const match = value.match(/^[A-Z_]+:\s*([\s\S]*)$/);
  return (match?.[1] || value || fallbackReason).trim();
}

// calculation_results.submission_id is a primary key; no timestamp sort is
// required. The schema has verified_at, not created_at. Preserve the existing
// identity and current-scoring-policy gates without changing rank calculation.
export const PUBLIC_SUBMISSION_STATUS_SQL = "SELECT s.status,CASE WHEN s.status='approved' AND s.identity_verified=1 AND c.engine_version=? AND c.data_version=? AND c.policy_id=COALESCE((SELECT v.policy_id FROM rotation_active a JOIN rotation_versions v ON v.id=a.version_id WHERE a.character=s.character),?) THEN c.score ELSE NULL END AS rank_score FROM submissions s LEFT JOIN calculation_results c ON c.submission_id=s.id WHERE s.id=? LIMIT 1";

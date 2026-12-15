/// Reasons offered when reporting content or an account. The ids are stored in
/// `reports/{id}.reason` and validated by firestore.rules.
class ReportReason {
  const ReportReason(this.id, this.label, [this.description = '']);
  final String id, label, description;
}

const List<ReportReason> kPostReportReasons = [
  ReportReason('spam', 'Spam or misleading', 'Repeated content, scams or a misleading title'),
  ReportReason('harassment', 'Harassment or bullying', 'Targets or intimidates a person'),
  ReportReason('hate', 'Hate speech', 'Attacks a group based on who they are'),
  ReportReason('nudity', 'Nudity or sexual content'),
  ReportReason('violence', 'Violence or dangerous content'),
  ReportReason('misinformation', 'False information', 'Claims presented as fact that are not true'),
  ReportReason('other', 'Something else'),
];

const List<ReportReason> kUserReportReasons = [
  ReportReason('spam', 'Spam or fake account'),
  ReportReason('impersonation', 'Impersonation', 'Pretends to be someone else'),
  ReportReason('harassment', 'Harassment or bullying'),
  ReportReason('hate', 'Hate speech'),
  ReportReason('nudity', 'Inappropriate profile content'),
  ReportReason('other', 'Something else'),
];

String reportReasonLabel(String id) {
  for (final r in [...kPostReportReasons, ...kUserReportReasons]) {
    if (r.id == id) return r.label;
  }
  return id;
}
